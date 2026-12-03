<?php

namespace App\Services;

use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use RuntimeException;

class JwtTokenService
{
    public function issue(int $userId): string
    {
        $now = Carbon::now()->timestamp;
        $payload = [
            'iss' => config('jwt.issuer'),
            'sub' => $userId,
            'iat' => $now,
            'exp' => $now + (int) config('jwt.ttl_minutes', 10080) * 60,
            'jti' => (string) Str::uuid(),
        ];
        $header = $this->encode(json_encode(['typ' => 'JWT', 'alg' => 'HS256'], JSON_THROW_ON_ERROR));
        $body = $this->encode(json_encode($payload, JSON_THROW_ON_ERROR));
        $signature = $this->encode(hash_hmac('sha256', "$header.$body", $this->secret(), true));

        return "$header.$body.$signature";
    }

    public function userId(string $token): ?int
    {
        $payload = $this->payload($token);
        if ($payload === null) {
            return null;
        }

        $subject = filter_var($payload['sub'] ?? null, FILTER_VALIDATE_INT);
        if ($subject === false || $subject < 1 || DB::table('revoked_tokens')->where('jti', $payload['jti'])->exists()) {
            return null;
        }

        return $subject;
    }

    public function revoke(string $token): void
    {
        $payload = $this->payload($token);
        if ($payload === null) {
            return;
        }

        DB::table('revoked_tokens')->where('expires_at', '<=', now())->delete();
        DB::table('revoked_tokens')->insertOrIgnore([
            'jti' => $payload['jti'],
            'expires_at' => Carbon::createFromTimestamp((int) $payload['exp']),
            'created_at' => now(),
            'updated_at' => now(),
        ]);
    }

    private function payload(string $token): ?array
    {
        $parts = explode('.', $token);
        if (count($parts) !== 3) {
            return null;
        }

        [$header, $payload, $signature] = $parts;
        $expected = $this->encode(hash_hmac('sha256', "$header.$payload", $this->secret(), true));
        if (! hash_equals($expected, $signature)) {
            return null;
        }

        $headerData = json_decode($this->decode($header), true);
        $payloadData = json_decode($this->decode($payload), true);
        if (! is_array($headerData)
            || ($headerData['alg'] ?? null) !== 'HS256'
            || ! is_array($payloadData)
            || ! is_string($payloadData['jti'] ?? null)
            || $payloadData['jti'] === '') {
            return null;
        }
        if (($payloadData['iss'] ?? null) !== config('jwt.issuer') || (int) ($payloadData['exp'] ?? 0) <= time()) {
            return null;
        }

        return $payloadData;
    }

    private function secret(): string
    {
        $secret = (string) (config('jwt.secret') ?: config('app.key'));
        if ($secret === '') {
            throw new RuntimeException('JWT_SECRET or APP_KEY must be configured.');
        }

        return $secret;
    }

    private function encode(string $value): string
    {
        return rtrim(strtr(base64_encode($value), '+/', '-_'), '=');
    }

    private function decode(string $value): string
    {
        $decoded = base64_decode(strtr($value, '-_', '+/'), true);

        return $decoded === false ? '' : $decoded;
    }
}
