<?php

namespace App\Services;

use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;
use Kreait\Firebase\Contract\Messaging;
use Kreait\Firebase\Factory;
use Kreait\Firebase\Messaging\CloudMessage;
use Kreait\Firebase\Messaging\Notification;
use Throwable;

class FirebasePushService
{
    private ?Messaging $messaging = null;

    private bool $messagingResolved = false;

    public function sendToUsers(array $userIds, string $title, string $body, array $data = []): void
    {
        if ($userIds === []) {
            return;
        }

        $tokens = DB::table('device_tokens')->whereIn('user_id', $userIds)->get(['token']);
        if ($tokens->isEmpty()) {
            return;
        }

        $messaging = $this->messaging();
        if ($messaging === null) {
            return;
        }

        $payload = collect($data)->map(fn ($value) => is_scalar($value) ? (string) $value : json_encode($value))->all();
        foreach ($tokens as $device) {
            try {
                $message = CloudMessage::new()
                    ->toToken($device->token)
                    ->withNotification(Notification::create($title, $body))
                    ->withData($payload);
                $messaging->send($message);
            } catch (Throwable $exception) {
                Log::warning('Firebase push delivery failed.', ['exception' => $exception::class]);
            }
        }
    }

    private function messaging(): ?Messaging
    {
        if ($this->messagingResolved) {
            return $this->messaging;
        }
        $this->messagingResolved = true;
        $credentials = config('services.firebase.credentials');
        if (! is_string($credentials) || $credentials === '') {
            Log::notice('Firebase push is disabled; set FIREBASE_CREDENTIALS to a Firebase Admin service-account file.');

            return null;
        }
        if (! is_file($credentials) || ! is_readable($credentials)) {
            Log::warning('Firebase push credentials are unavailable at the configured path.');

            return null;
        }

        try {
            $this->messaging = (new Factory)->withServiceAccount($credentials)->createMessaging();
        } catch (Throwable $exception) {
            Log::error('Firebase Admin SDK could not be initialized.', ['exception' => $exception::class]);
        }

        return $this->messaging;
    }
}
