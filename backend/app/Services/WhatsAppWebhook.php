<?php

namespace App\Services;

use App\Models\OtpVerification;
use App\Support\Usage;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Str;

/** Messages WhatsApp reçus de Meta : "SELLAM-123456" envoyé depuis le numéro à vérifier. */
class WhatsAppWebhook
{
    public function __construct(private WhatsAppReplier $replier) {}

    public function signatureIsValid(string $body, string $header): bool
    {
        $secret = config('otp.whatsapp.app_secret');
        if (! $secret || ! str_starts_with($header, 'sha256=')) {
            return false;
        }

        return hash_equals('sha256='.hash_hmac('sha256', $body, $secret), $header);
    }

    public function handle(array $payload): void
    {
        foreach ($payload['entry'] ?? [] as $entry) {
            foreach ($entry['changes'] ?? [] as $change) {
                foreach ($change['value']['messages'] ?? [] as $message) {
                    $this->message($message);
                }
            }
        }
    }

    private function message(array $message): void
    {
        $id = (string) ($message['id'] ?? '');
        $from = '+'.preg_replace('/\D+/', '', (string) ($message['from'] ?? ''));
        $text = strtoupper(trim((string) ($message['text']['body'] ?? '')));
        // Les autres messages (bonjour, photo...) sont ignorés : pas de réponse automatique hors vérification.
        if ($id === '' || ! preg_match('/SELLAM-(\d{'.config('otp.length').'})/', $text, $m)) {
            return;
        }

        [$outcome, $locale] = DB::transaction(function () use ($id, $from, $m) {
            // Idempotence : un message rejoué par Meta n'est traité qu'une fois (et ne reçoit qu'une réponse).
            if (DB::table('whatsapp_messages')->insertOrIgnore(['message_id' => $id, 'from' => $from, 'created_at' => now()]) === 0) {
                return [null, null];
            }

            $verification = OtpVerification::where('channel', 'whatsapp')
                ->where('phone', $from)
                ->where('status', OtpVerification::PENDING)
                ->where('expires_at', '>', now())
                ->latest()
                ->lockForUpdate()
                ->first();
            if (! $verification) {
                // Langue de la dernière demande de ce numéro, s'il y en a eu une ; sinon les deux langues.
                $last = OtpVerification::where('channel', 'whatsapp')->where('phone', $from)->latest()->value('locale');

                return [WhatsAppReplier::NO_REQUEST, $last];
            }
            $locale = $verification->locale;
            $verification->increment('attempts');
            if ($verification->attempts > config('otp.max_attempts')) {
                $verification->update(['status' => OtpVerification::EXPIRED]);

                return [WhatsAppReplier::TOO_MANY, $locale];
            }
            if (! Hash::check($m[1], $verification->code_hash)) {
                return [WhatsAppReplier::WRONG_CODE, $locale];
            }
            $verification->update([
                'status' => OtpVerification::VERIFIED,
                'verified_at' => now(),
                'wa_message_id' => $id,
            ]);

            return [WhatsAppReplier::VERIFIED, $locale];
        });

        if ($outcome) {
            // no_request revient souvent quand le WhatsApp de l'utilisateur est sur un autre numéro que celui saisi.
            Usage::event('otp.whatsapp.message', ['outcome' => $outcome, 'phone' => Usage::maskPhone($from)], $outcome === WhatsAppReplier::VERIFIED ? 'info' : 'notice');
            // Après la réponse HTTP : Meta attend un 200 rapide, l'envoi ne doit pas le retarder.
            defer(fn () => $this->replier->reply($from, $outcome, $id, $locale));
        }
    }

    /** Charge utile au format Meta, pour le pilote log et les tests. */
    public static function fakePayload(string $phone, string $text, ?string $messageId = null): array
    {
        return ['object' => 'whatsapp_business_account', 'entry' => [[
            'id' => 'test',
            'changes' => [[
                'field' => 'messages',
                'value' => [
                    'messaging_product' => 'whatsapp',
                    'messages' => [[
                        'from' => ltrim($phone, '+'),
                        'id' => $messageId ?? 'wamid.'.Str::random(20),
                        'timestamp' => (string) now()->getTimestamp(),
                        'type' => 'text',
                        'text' => ['body' => $text],
                    ]],
                ],
            ]],
        ]]];
    }
}
