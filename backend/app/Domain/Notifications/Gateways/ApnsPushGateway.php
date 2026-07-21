<?php

declare(strict_types=1);

namespace App\Domain\Notifications\Gateways;

use App\Domain\Notifications\Contracts\PushGateway;
use App\Domain\Users\Models\UserDevice;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use Throwable;

final class ApnsPushGateway implements PushGateway
{
    public function send(UserDevice $device, array $message): array
    {
        $topic = (string) config('push.apns.topic', '');
        $teamId = (string) config('push.apns.team_id', '');
        $keyId = (string) config('push.apns.key_id', '');
        $privateKey = (string) config('push.apns.private_key', '');

        if ($topic === '' || $teamId === '' || $keyId === '' || $privateKey === '') {
            Log::warning('APNs push skipped due to missing configuration.');

            return [
                'success' => false,
                'status' => null,
                'reason' => 'missing_apns_config',
                'deactivate' => false,
            ];
        }

        $host = $device->app_env === 'sandbox'
            ? (string) config('push.apns.sandbox_host', 'https://api.sandbox.push.apple.com')
            : (string) config('push.apns.host', 'https://api.push.apple.com');

        $jwt = $this->buildJwt(
            teamId: $teamId,
            keyId: $keyId,
            privateKey: $privateKey,
        );

        if ($jwt === null) {
            return [
                'success' => false,
                'status' => null,
                'reason' => 'jwt_build_failed',
                'deactivate' => false,
            ];
        }

        $token = trim(str_replace(' ', '', (string) $device->device_token));

        try {
            $response = Http::withOptions([
                'version' => 2.0,
                'timeout' => 8,
                'http_errors' => false,
            ])->withHeaders([
                'authorization' => 'bearer ' . $jwt,
                'apns-topic' => $topic,
                'apns-push-type' => 'alert',
                'apns-priority' => '10',
            ])->post(rtrim($host, '/') . '/3/device/' . $token, [
                'aps' => [
                    'alert' => [
                        'title' => (string) ($message['title'] ?? 'Qarz Qurs'),
                        'body' => (string) ($message['body'] ?? 'There is a new update.'),
                    ],
                    'sound' => (string) ($message['sound'] ?? 'default'),
                    'content-available' => 1,
                ],
                'data' => $message['data'] ?? [],
            ]);
        } catch (Throwable $e) {
            Log::warning('APNs push request failed.', [
                'device_id' => (int) $device->id,
                'error' => $e->getMessage(),
            ]);

            return [
                'success' => false,
                'status' => null,
                'reason' => $e->getMessage(),
                'deactivate' => false,
            ];
        }

        $status = $response->status();
        $reason = (string) ($response->json('reason') ?? '');

        if ($status === 200) {
            return [
                'success' => true,
                'status' => $status,
                'reason' => null,
                'deactivate' => false,
            ];
        }

        $deactivate = in_array($reason, [
            'BadDeviceToken',
            'Unregistered',
            'DeviceTokenNotForTopic',
        ], true);

        return [
            'success' => false,
            'status' => $status,
            'reason' => $reason !== '' ? $reason : 'apns_error',
            'deactivate' => $deactivate,
        ];
    }

    private function buildJwt(string $teamId, string $keyId, string $privateKey): ?string
    {
        $header = ['alg' => 'ES256', 'kid' => $keyId];
        $claims = ['iss' => $teamId, 'iat' => time()];

        $headerEncoded = $this->base64UrlEncode((string) json_encode($header, JSON_UNESCAPED_SLASHES));
        $claimsEncoded = $this->base64UrlEncode((string) json_encode($claims, JSON_UNESCAPED_SLASHES));
        $signingInput = $headerEncoded . '.' . $claimsEncoded;

        $pem = str_contains($privateKey, '-----BEGIN PRIVATE KEY-----')
            ? str_replace('\n', "\n", $privateKey)
            : null;

        if ($pem === null) {
            return null;
        }

        $signature = '';
        $ok = openssl_sign($signingInput, $signature, $pem, OPENSSL_ALGO_SHA256);
        if (! $ok) {
            return null;
        }

        return $signingInput . '.' . $this->base64UrlEncode($signature);
    }

    private function base64UrlEncode(string $data): string
    {
        return rtrim(strtr(base64_encode($data), '+/', '-_'), '=');
    }
}
