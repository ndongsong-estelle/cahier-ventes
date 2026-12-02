<?php

namespace App\Http\Controllers\Auth;

use App\Http\Controllers\Controller;
use App\Models\OtpVerification;
use App\Services\AccountService;
use App\Services\DeviceRegistrar;
use App\Services\WhatsAppWebhook;
use App\Sms\SmsSender;
use App\Support\ApiError;
use App\Support\PhoneNumber;
use App\Support\Usage;
use App\Support\VerificationConfig;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Log;
use Symfony\Component\HttpFoundation\Response;

/** Vérification du numéro : WhatsApp inversé et/ou SMS, activables séparément (03-decisions, Compte). */
class VerificationController extends Controller
{
    public function config(): JsonResponse
    {
        return response()->json([
            'mode' => VerificationConfig::mode(),
            'whatsapp' => VerificationConfig::whatsapp(),
            'sms' => VerificationConfig::sms(),
            'poll_seconds' => config('otp.whatsapp.poll_seconds'),
            'ttl_seconds' => config('otp.ttl'),
            'support_whatsapp' => config('pilote.support_whatsapp'),
        ]);
    }

    public function whatsappInit(Request $request): JsonResponse
    {
        if (! VerificationConfig::whatsapp()) {
            return $this->channelOff('WhatsApp');
        }
        $data = $request->validate(['phone' => 'required|string|max:20'] + DeviceRegistrar::rules());
        $phone = PhoneNumber::normalizeCameroon($data['phone']);
        if (! $phone) {
            return $this->invalidPhone();
        }

        $code = $this->newCode();
        $verification = $this->start($phone, 'whatsapp', $code, $data['device']);
        $text = "SELLAM-$code";
        Usage::event('otp.whatsapp.init', ['verification' => $verification->id, 'phone' => Usage::maskPhone($phone)]);
        if (VerificationConfig::logDriver()) {
            Log::info("[WhatsApp] $phone doit envoyer : $text (demande {$verification->id})");
        }

        // Le code circule dans le message WhatsApp que l'utilisateur envoie lui-même depuis son numéro :
        // c'est l'expéditeur vérifié par Meta qui prouve la possession du numéro.
        return response()->json([
            'id' => $verification->id,
            'wa_link' => 'https://wa.me/'.config('otp.whatsapp.business_number').'?text='.rawurlencode($text),
            'expires_at' => $verification->expires_at->toIso8601String(),
        ], 201);
    }

    public function whatsappStatus(string $id): JsonResponse
    {
        $verification = OtpVerification::where('channel', 'whatsapp')->find($id);
        if (! $verification) {
            return ApiError::make('not_found', 'Demande introuvable.', 404);
        }

        return $this->deliver($verification);
    }

    /** Vérification de l'abonnement par Meta (GET avec hub.challenge). */
    public function webhookVerify(Request $request): Response
    {
        $token = config('otp.whatsapp.verify_token');
        if ($request->query('hub_mode') === 'subscribe' && $token && hash_equals($token, (string) $request->query('hub_verify_token'))) {
            return response((string) $request->query('hub_challenge'), 200)->header('Content-Type', 'text/plain');
        }

        return response('Forbidden', 403);
    }

    public function webhook(Request $request, WhatsAppWebhook $webhook): JsonResponse
    {
        if (! $webhook->signatureIsValid($request->getContent(), (string) $request->header('X-Hub-Signature-256'))) {
            // Le plus souvent : WHATSAPP_APP_SECRET faux ou absent.
            Usage::event('otp.whatsapp.bad_signature', ['secret_set' => (bool) config('otp.whatsapp.app_secret')], 'warning');

            return ApiError::make('bad_signature', 'Signature invalide.', 401);
        }
        $webhook->handle($request->json()->all());

        // Toujours 200 : Meta ne doit pas rejouer un message déjà traité.
        return response()->json(['ok' => true]);
    }

    /** Pilote log seulement : simule le message WhatsApp de l'utilisateur. */
    public function simulate(Request $request, WhatsAppWebhook $webhook): JsonResponse
    {
        if (! VerificationConfig::logDriver()) {
            return ApiError::make('not_found', 'Introuvable.', 404);
        }
        $data = $request->validate(['phone' => 'required|string|max:20', 'text' => 'required|string|max:40']);
        $phone = PhoneNumber::normalizeCameroon($data['phone']) ?? '';
        $webhook->handle(WhatsAppWebhook::fakePayload($phone, $data['text']));

        return response()->json(['ok' => true]);
    }

    public function smsSend(Request $request, SmsSender $sms): JsonResponse
    {
        if (! VerificationConfig::sms()) {
            return $this->channelOff('SMS');
        }
        $data = $request->validate(['phone' => 'required|string|max:20'] + DeviceRegistrar::rules());
        $phone = PhoneNumber::normalizeCameroon($data['phone']);
        if (! $phone) {
            return $this->invalidPhone();
        }
        $last = OtpVerification::where('phone', $phone)->where('channel', 'sms')->latest()->first();
        if ($last && $last->created_at->gt(now()->subSeconds(config('otp.resend_cooldown')))) {
            return ApiError::make('too_soon', 'Patientez une minute avant de demander un nouveau code.', 429);
        }

        $code = $this->newCode();
        $verification = $this->start($phone, 'sms', $code, $data['device']);
        try {
            $sms->send($phone, $this->smsText($code));
        } catch (\Throwable $e) {
            Usage::event('otp.sms.send_failed', ['verification' => $verification->id, 'phone' => Usage::maskPhone($phone), 'error' => class_basename($e)], 'error');
            throw $e;
        }
        Usage::event('otp.sms.sent', ['verification' => $verification->id, 'phone' => Usage::maskPhone($phone)]);

        return response()->json([
            'id' => $verification->id,
            'expires_at' => $verification->expires_at->toIso8601String(),
        ], 201);
    }

    public function smsVerify(Request $request): JsonResponse
    {
        $data = $request->validate(['id' => 'required|uuid', 'code' => 'required|digits:'.config('otp.length')]);

        return DB::transaction(function () use ($data) {
            $verification = OtpVerification::where('channel', 'sms')->lockForUpdate()->find($data['id']);
            if (! $verification || $verification->status !== OtpVerification::PENDING || $verification->isExpired()) {
                return ApiError::make('expired', 'Ce code a expiré. Demandez-en un nouveau.', 410);
            }
            if ($verification->attempts >= config('otp.max_attempts')) {
                $verification->update(['status' => OtpVerification::EXPIRED]);

                return ApiError::make('expired', 'Trop d’essais. Demandez un nouveau code.', 410);
            }
            $verification->increment('attempts');
            if (! Hash::check($data['code'], $verification->code_hash)) {
                Usage::event('otp.sms.wrong_code', ['verification' => $verification->id, 'attempts' => $verification->attempts], 'notice');

                return ApiError::make('wrong_code', 'Ce code ne correspond pas.', 422);
            }
            $verification->update(['status' => OtpVerification::VERIFIED, 'verified_at' => now()]);

            return $this->deliver($verification);
        });
    }

    /** Demande vérifiée : ouvre la session une seule fois (la demande passe à "used"). */
    private function deliver(OtpVerification $verification): JsonResponse
    {
        return DB::transaction(function () use ($verification) {
            $verification = OtpVerification::lockForUpdate()->find($verification->id);
            if ($verification->status !== OtpVerification::VERIFIED) {
                return response()->json(['status' => $verification->publicStatus()]);
            }
            $verification->update(['status' => OtpVerification::USED]);
            $login = AccountService::loginVerified($verification->phone, $verification->device ?? []);
            Usage::event('auth.verified', [
                'channel' => $verification->channel,
                'verification' => $verification->id,
                'user' => $login['user']->id,
                'created' => $login['created'],
                'seconds' => (int) $verification->created_at->diffInSeconds(now()),
            ]);

            return response()->json(['status' => OtpVerification::VERIFIED]
                + AccountService::payload($login['user'], $login['token'], $login['created']));
        });
    }

    private function start(string $phone, string $channel, string $code, array $device): OtpVerification
    {
        // Une seule demande en attente par numéro et par canal.
        OtpVerification::where('phone', $phone)->where('channel', $channel)
            ->where('status', OtpVerification::PENDING)->update(['status' => OtpVerification::EXPIRED]);

        return OtpVerification::create([
            'phone' => $phone,
            'channel' => $channel,
            'code_hash' => Hash::make($code),
            'device' => $device,
            'expires_at' => now()->addSeconds(config('otp.ttl')),
            'locale' => app()->getLocale(),
        ]);
    }

    private function newCode(): string
    {
        $length = config('otp.length');

        return str_pad((string) random_int(0, 10 ** $length - 1), $length, '0', STR_PAD_LEFT);
    }

    // Texte sans accents : reste en GSM-7, un seul SMS facturé.
    private function smsText(string $code): string
    {
        $text = __('Sellam Now : votre code est :code. Valable 10 min. Ne le communiquez a personne.', ['code' => $code]);

        return ($hash = config('otp.android_app_hash')) ? "$text\n$hash" : $text;
    }

    private function channelOff(string $name): JsonResponse
    {
        return ApiError::make('channel_disabled', __('La vérification par :name est désactivée.', ['name' => $name]), 403);
    }

    private function invalidPhone(): JsonResponse
    {
        return ApiError::make('invalid_phone', 'Ce numéro ne semble pas correct.', 422);
    }
}
