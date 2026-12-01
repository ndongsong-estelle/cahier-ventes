<?php

namespace App\Services;

use App\Models\OtpVerification;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Str;

/** Messages WhatsApp reçus de Meta : "SELLAM-123456" envoyé depuis le numéro à vérifier. */
class WhatsAppWebhook
{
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
        if ($id === '' || ! preg_match('/SELLAM-(\d{'.config('otp.length').'})/', $text, $m)) {
            return;
        }

        DB::transaction(function () use ($id, $from, $m) {
            // Idempotence : un message rejoué par Meta n'est traité qu'une fois.
            if (DB::table('whatsapp_messages')->insertOrIgnore(['message_id' => $id, 'from' => $from, 'created_at' => now()]) === 0) {
                return;
            }

            $verification = OtpVerification::where('channel', 'whatsapp')
                ->where('phone', $from)
                ->where('status', OtpVerification::PENDING)
                ->where('expires_at', '>', now())
                ->latest()
                ->lockForUpdate()
                ->first();
            if (! $verification) {
                return;
            }
            $verification->increment('attempts');
            if ($verification->attempts > config('otp.max_attempts')) {
                $verification->update(['status' => OtpVerification::EXPIRED]);

                return;
            }
            if (Hash::check($m[1], $verification->code_hash)) {
                $verification->update([
                    'status' => OtpVerification::VERIFIED,
                    'verified_at' => now(),
                    'wa_message_id' => $id,
                ]);
            }
        });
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
