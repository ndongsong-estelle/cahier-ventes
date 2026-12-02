<?php

namespace App\Services;

use App\Support\Usage;
use App\Support\VerificationConfig;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Str;
use Throwable;

/**
 * Réponse WhatsApp à l'utilisateur après son message "SELLAM-123456" (API Cloud de Meta).
 * Gratuite : elle part dans les 24 h qui suivent un message de l'utilisateur (conversation de service).
 */
class WhatsAppReplier
{
    public const VERIFIED = 'verified';

    public const WRONG_CODE = 'wrong_code';

    public const NO_REQUEST = 'no_request';

    public const TOO_MANY = 'too_many';

    /**
     * Texte de la réponse dans la langue de l'app au moment de la demande (fr ou en).
     * Langue inconnue (aucune demande pour ce numéro) : les deux langues.
     */
    public static function text(string $outcome, ?string $locale = 'fr'): string
    {
        $fr = match ($outcome) {
            self::VERIFIED => "C'est bon, votre numéro est vérifié. Retournez dans Sellam Now : la connexion se fait toute seule.",
            self::WRONG_CODE => 'Ce code ne correspond pas. Retournez dans Sellam Now, touchez « Recommencer » et envoyez le message sans le modifier.',
            self::TOO_MANY => "Trop d'essais. Retournez dans Sellam Now et touchez « Recommencer ».",
            default => "Nous n'avons pas de demande en cours pour ce numéro WhatsApp. Dans Sellam Now, saisissez le numéro de ce WhatsApp, puis recommencez.",
        };

        return $locale === null ? $fr."\n\n".__($fr, [], 'en') : __($fr, [], $locale);
    }

    /** Envoie la réponse ; une panne de Meta ne doit jamais faire échouer le webhook. */
    public function reply(string $to, string $outcome, ?string $replyTo = null, ?string $locale = 'fr'): void
    {
        $text = self::text($outcome, $locale);
        if (VerificationConfig::logDriver()) {
            Log::info("[WhatsApp] réponse à $to : $text");

            return;
        }

        $token = config('otp.whatsapp.access_token');
        $phoneNumberId = config('otp.whatsapp.phone_number_id');
        if (config('otp.otp_driver') !== 'meta' || ! $token || ! $phoneNumberId) {
            Usage::event('otp.whatsapp.reply_skipped', ['reason' => 'not_configured'], 'notice');

            return;
        }

        try {
            Http::withToken($token)
                ->timeout(10)
                ->post('https://graph.facebook.com/'.config('otp.whatsapp.graph_version')."/$phoneNumberId/messages", array_filter([
                    'messaging_product' => 'whatsapp',
                    'recipient_type' => 'individual',
                    'to' => ltrim($to, '+'),
                    'type' => 'text',
                    'text' => ['body' => $text],
                    'context' => $replyTo ? ['message_id' => $replyTo] : null,
                ]))
                ->throw();
            Usage::event('otp.whatsapp.reply_sent', ['outcome' => $outcome]);
        } catch (Throwable $e) {
            // 401 : jeton expiré ou sans autorisation ; 400 : numéro hors fenêtre de 24 h ou mal formé.
            Usage::event('otp.whatsapp.reply_failed', ['outcome' => $outcome, 'error' => Str::limit($e->getMessage(), 200)], 'error');
            report($e);
        }
    }
}
