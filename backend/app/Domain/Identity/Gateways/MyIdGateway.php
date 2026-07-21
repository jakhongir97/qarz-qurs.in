<?php

declare(strict_types=1);

namespace App\Domain\Identity\Gateways;

use App\Domain\Identity\Contracts\IdentityVerificationGateway;
use App\Domain\Identity\Exceptions\MyIdRequestException;
use App\Domain\Shared\Exceptions\DomainException;
use Illuminate\Http\Client\ConnectionException;
use Illuminate\Http\Client\PendingRequest;
use Illuminate\Http\Client\Response;
use Illuminate\Support\Arr;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;

final class MyIdGateway implements IdentityVerificationGateway
{
    private const DEBUG_BASE_URL = 'https://api.devmyid.uz';

    private const PRODUCTION_BASE_URL = 'https://api.myid.uz';

    /**
     * @return array<string,mixed>
     */
    public function createSession(array $payload = [], ?string $correlationId = null): array
    {
        $sdkConfig = $this->sdkConfig();
        $endpoint = '/api/v2/sdk/sessions';
        $requestPayload = $this->withoutEmptyValues($payload);
        $correlationId = $this->correlationId($correlationId);
        $requestId = $this->requestId();

        $this->logRequest($endpoint, 'POST', $requestId, $correlationId);

        try {
            $response = $this->request()
                ->withToken($this->accessToken($correlationId))
                ->post($endpoint, $requestPayload);
            $this->logResponse($endpoint, $response, $requestId, $correlationId);
        } catch (ConnectionException) {
            $this->logConnectionFailure($endpoint, $requestId, $correlationId);

            throw new DomainException(
                message: 'Unable to connect to MyID.',
                status: 502,
                codeKey: 'identity.myid.connection_failed'
            );
        }

        $this->throwIfFailed($response, 'Unable to create MyID session.', $endpoint, $correlationId);

        $body = $this->json($response);
        $sessionId = Arr::get($body, 'session_id');

        if (! is_string($sessionId) || trim($sessionId) === '') {
            throw new DomainException(
                message: 'MyID returned an invalid session response.',
                status: 502,
                codeKey: 'identity.myid.invalid_session_response'
            );
        }

        return [
            'provider' => 'myid',
            'flow' => 'mobile_sdk',
            'session_id' => trim($sessionId),
            'correlation_id' => $correlationId,
            'expires_in_seconds' => 600,
            '_provider_http_status' => $response->status(),
            '_provider_response_payload' => $body,
        ] + $sdkConfig;
    }

    /**
     * @return array<string,mixed>
     */
    public function getData(string $code, ?string $correlationId = null): array
    {
        $endpoint = '/api/v1/sdk/data';
        $queryPayload = ['code' => $code];
        $correlationId = $this->correlationId($correlationId);
        $requestId = $this->requestId();

        $this->logRequest($endpoint, 'GET', $requestId, $correlationId);

        try {
            $response = $this->request()
                ->withToken($this->accessToken($correlationId))
                ->get($endpoint, $queryPayload);
            $this->logResponse($endpoint, $response, $requestId, $correlationId);
        } catch (ConnectionException) {
            $this->logConnectionFailure($endpoint, $requestId, $correlationId);

            throw new DomainException(
                message: 'Unable to connect to MyID.',
                status: 502,
                codeKey: 'identity.myid.connection_failed'
            );
        }

        $this->throwIfFailed($response, 'Unable to fetch MyID verification data.', $endpoint, $correlationId);

        return $this->json($response);
    }

    private function accessToken(string $correlationId): string
    {
        $clientId = trim((string) config('services.myid.client_id', ''));
        $clientSecret = trim((string) config('services.myid.client_secret', ''));

        if ($clientId === '' || $clientSecret === '') {
            throw new DomainException(
                message: 'MyID is not configured.',
                status: 503,
                codeKey: 'identity.myid.not_configured'
            );
        }

        $cacheKey = 'myid.access_token.'.sha1($this->baseUrl().'|'.$clientId);

        $cachedToken = Cache::get($cacheKey);
        if (is_string($cachedToken) && trim($cachedToken) !== '') {
            return trim($cachedToken);
        }

        $endpoint = '/api/v1/auth/clients/access-token';
        $requestPayload = [
            'client_id' => $clientId,
            'client_secret' => $clientSecret,
        ];
        $requestId = $this->requestId();

        $this->logRequest($endpoint, 'POST', $requestId, $correlationId);

        try {
            $response = $this->request()->post($endpoint, $requestPayload);
            $this->logResponse($endpoint, $response, $requestId, $correlationId);
        } catch (ConnectionException) {
            $this->logConnectionFailure($endpoint, $requestId, $correlationId);

            throw new DomainException(
                message: 'Unable to connect to MyID.',
                status: 502,
                codeKey: 'identity.myid.connection_failed'
            );
        }

        $this->throwIfFailed($response, 'Unable to authenticate with MyID.', $endpoint, $correlationId);

        $body = $this->json($response);
        $token = Arr::get($body, 'access_token');
        if (! is_string($token) || trim($token) === '') {
            throw new DomainException(
                message: 'MyID returned an invalid token response.',
                status: 502,
                codeKey: 'identity.myid.invalid_token_response'
            );
        }

        $expiresIn = Arr::get($body, 'expires_in');
        $ttl = is_numeric($expiresIn) ? max(((int) $expiresIn) - 60, 60) : 300;

        Cache::put($cacheKey, trim($token), $ttl);

        return trim($token);
    }

    /**
     * @return array<string,string>
     */
    private function sdkConfig(): array
    {
        $clientHashId = trim((string) config('services.myid.client_hash_id', ''));
        $clientHash = trim((string) config('services.myid.client_hash', ''));

        if ($clientHashId === '' || $clientHash === '') {
            throw new DomainException(
                message: 'MyID is not configured.',
                status: 503,
                codeKey: 'identity.myid.not_configured'
            );
        }

        $this->baseUrl();
        $environment = $this->environment();

        return [
            'client_hash_id' => $clientHashId,
            'client_hash' => $clientHash,
            'environment' => $environment,
        ];
    }

    private function request(): PendingRequest
    {
        return Http::baseUrl($this->baseUrl())
            ->acceptJson()
            ->asJson()
            ->timeout((int) config('services.myid.timeout', 15));
    }

    private function baseUrl(): string
    {
        $baseUrl = rtrim(trim((string) config('services.myid.base_url', '')), '/');
        $environment = $this->environment();
        $expectedBaseUrl = match ($environment) {
            'debug' => self::DEBUG_BASE_URL,
            'production' => self::PRODUCTION_BASE_URL,
            default => null,
        };

        if ($baseUrl !== $expectedBaseUrl) {
            throw new DomainException(
                message: 'MyID environment and base URL do not match.',
                status: 503,
                codeKey: 'identity.myid.not_configured'
            );
        }

        return $baseUrl;
    }

    private function environment(): string
    {
        return strtolower(trim((string) config('services.myid.environment', 'debug')));
    }

    /**
     * @param  array<string,mixed>  $payload
     * @return array<string,mixed>
     */
    private function withoutEmptyValues(array $payload): array
    {
        return array_filter($payload, static fn (mixed $value): bool => $value !== null && $value !== '');
    }

    private function throwIfFailed(Response $response, string $message, string $endpoint, string $correlationId): void
    {
        if ($response->successful()) {
            return;
        }

        $body = $this->responsePayload($response);
        $detail = is_array($body) ? Arr::get($body, 'detail') : null;

        throw new MyIdRequestException(
            message: is_string($detail) && trim($detail) !== '' ? $detail : $message,
            status: $response->status() >= 500 ? 502 : $response->status(),
            codeKey: 'identity.myid.request_failed',
            endpoint: $endpoint,
            httpStatus: $response->status(),
            responsePayload: $body,
            correlationId: $correlationId,
        );
    }

    private function logRequest(
        string $endpoint,
        string $method,
        string $requestId,
        string $correlationId
    ): void {
        if (! $this->shouldLogResponses()) {
            return;
        }

        Log::info('MyID request sending.', [
            'correlation_id' => $correlationId,
            'request_id' => $requestId,
            'step' => 'request',
            'method' => $method,
            'endpoint' => $endpoint,
        ]);
    }

    private function logResponse(string $endpoint, Response $response, string $requestId, string $correlationId): void
    {
        if (! $this->shouldLogResponses()) {
            return;
        }

        Log::info('MyID response received.', [
            'correlation_id' => $correlationId,
            'request_id' => $requestId,
            'step' => 'response',
            'endpoint' => $endpoint,
            'status' => $response->status(),
            'successful' => $response->successful(),
        ]);
    }

    private function logConnectionFailure(string $endpoint, string $requestId, string $correlationId): void
    {
        if (! $this->shouldLogResponses()) {
            return;
        }

        Log::warning('MyID connection failed.', [
            'correlation_id' => $correlationId,
            'request_id' => $requestId,
            'step' => 'connection_failed',
            'endpoint' => $endpoint,
        ]);
    }

    private function shouldLogResponses(): bool
    {
        return (bool) config('services.myid.log_responses', false);
    }

    private function requestId(): string
    {
        return 'myid_'.bin2hex(random_bytes(8));
    }

    private function correlationId(?string $correlationId): string
    {
        $correlationId = is_string($correlationId) ? trim($correlationId) : '';

        if ($correlationId !== '') {
            return $correlationId;
        }

        return 'corr_'.bin2hex(random_bytes(16));
    }

    /**
     * @return array<string,mixed>
     */
    private function responsePayload(Response $response): array
    {
        $body = $response->json();

        if (is_array($body)) {
            /** @var array<string,mixed> $body */
            return $body;
        }

        return [
            'raw_body' => $response->body(),
        ];
    }

    /**
     * @return array<string,mixed>
     */
    private function json(Response $response): array
    {
        $body = $response->json();

        if (! is_array($body)) {
            throw new DomainException(
                message: 'MyID returned an invalid JSON response.',
                status: 502,
                codeKey: 'identity.myid.invalid_json_response'
            );
        }

        /** @var array<string,mixed> $body */
        return $body;
    }
}
