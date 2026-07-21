<?php

declare(strict_types=1);

namespace App\Domain\Identity\Actions;

use App\Domain\Auth\Support\PhoneNormalizer;
use App\Domain\Identity\Contracts\IdentityVerificationGateway;
use App\Domain\Identity\Enums\UserIdentityVerificationStatusEnum;
use App\Domain\Identity\Exceptions\MyIdRequestException;
use App\Domain\Identity\Models\MyIdResponse;
use App\Domain\Identity\Models\UserIdentityVerification;
use App\Domain\Legal\Actions\EnsureRequiredLegalDocumentsAcceptedAction;
use App\Domain\Legal\Actions\RecordLegalAcceptancesAction;
use App\Domain\Shared\Exceptions\DomainException;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Str;

final readonly class CreateMyIdVerificationSessionAction
{
    public function __construct(
        private IdentityVerificationGateway $gateway,
        private EnsureRequiredLegalDocumentsAcceptedAction $ensureRequiredLegalDocumentsAccepted,
        private RecordLegalAcceptancesAction $recordLegalAcceptances,
    ) {}

    /**
     * @param  array<string,mixed>  $sessionPayload
     * @param  array<int,array<string,mixed>>  $acceptedLegalDocuments
     * @param  array<string,mixed>  $acceptanceMetadata
     */
    public function execute(
        array $sessionPayload = [],
        array $acceptedLegalDocuments = [],
        array $acceptanceMetadata = [],
        ?string $correlationId = null,
        ?int $userId = null,
    ): UserIdentityVerification {
        $acceptedVersions = $this->ensureRequiredLegalDocumentsAccepted->execute('auth', $acceptedLegalDocuments);
        $sessionPayload = $this->normalizedBoundSessionPayload($sessionPayload, $userId);

        try {
            $sdkPayload = $this->gateway->createSession($sessionPayload, $correlationId);
        } catch (MyIdRequestException $exception) {
            MyIdResponse::query()->create([
                'user_id' => $userId,
                'correlation_id' => $exception->correlationId() ?? $correlationId,
                'user_identity_verification_id' => null,
                'provider' => 'myid',
                'response_type' => $exception->endpoint() === '/api/v1/auth/clients/access-token'
                    ? MyIdResponse::TYPE_ACCESS_TOKEN_FAILED
                    : MyIdResponse::TYPE_SESSION_FAILED,
                'endpoint' => $exception->endpoint(),
                'http_status' => $exception->httpStatus(),
                'received_at' => now(),
                'response_payload' => $exception->responsePayload(),
            ]);

            throw $exception;
        }

        $providerHttpStatus = $sdkPayload['_provider_http_status'] ?? null;
        $providerResponsePayload = $sdkPayload['_provider_response_payload'] ?? $sdkPayload;
        $correlationId = is_string($sdkPayload['correlation_id'] ?? null) ? $sdkPayload['correlation_id'] : $correlationId;
        unset($sdkPayload['_provider_http_status'], $sdkPayload['_provider_response_payload']);

        $providerSessionId = trim((string) ($sdkPayload['session_id'] ?? ''));
        $clientHash = trim((string) ($sdkPayload['client_hash'] ?? ''));
        $clientHashId = trim((string) ($sdkPayload['client_hash_id'] ?? ''));
        $environment = strtolower(trim((string) ($sdkPayload['environment'] ?? '')));
        $contractContext = [
            'correlation_id' => $correlationId,
            'environment' => $environment === '' ? 'missing' : substr($environment, 0, 32),
            'has_session_id' => $providerSessionId !== '',
            'has_client_hash' => $clientHash !== '',
            'has_client_hash_id' => $clientHashId !== '',
        ];

        if (! in_array($environment, ['debug', 'production'], true)) {
            Log::warning('MyID SDK session contract rejected.', $contractContext + [
                'reason' => 'unsupported_environment',
            ]);

            throw new DomainException(
                message: 'MyID environment is not configured.',
                status: 503,
                codeKey: 'identity.myid.not_configured'
            );
        }

        if ($providerSessionId === '' || $clientHash === '' || $clientHashId === '') {
            Log::warning('MyID SDK session contract rejected.', $contractContext + [
                'reason' => 'missing_sdk_configuration',
            ]);

            throw new DomainException(
                message: 'MyID returned an invalid session response.',
                status: 502,
                codeKey: 'identity.myid.invalid_session_response'
            );
        }

        $sdkPayload['session_id'] = $providerSessionId;
        $sdkPayload['client_hash'] = $clientHash;
        $sdkPayload['client_hash_id'] = $clientHashId;
        $sdkPayload['environment'] = $environment;

        Log::info('MyID SDK session contract validated.', $contractContext);

        $sdkPayload['_completion_binding'] = [
            'user_id' => $userId,
            'phone_number' => (string) $sessionPayload['phone_number'],
            'pass_data' => (string) $sessionPayload['pass_data'],
            'birth_date' => (string) $sessionPayload['birth_date'],
            'provider_session_hash' => hash('sha256', $providerSessionId),
        ];

        return DB::transaction(function () use (
            $sdkPayload,
            $acceptedVersions,
            $acceptanceMetadata,
            $correlationId,
            $providerHttpStatus,
            $providerResponsePayload,
            $userId
        ): UserIdentityVerification {
            $externalId = (string) Str::uuid();
            $completionToken = bin2hex(random_bytes(32));
            $acceptedAt = now();
            $completionTokenTtl = max(60, min(
                3600,
                (int) config('identity.completion_token_ttl_seconds', 600),
                is_numeric($sdkPayload['expires_in_seconds'] ?? null)
                    ? (int) $sdkPayload['expires_in_seconds']
                    : 600,
            ));

            /** @var UserIdentityVerification $verification */
            $verification = UserIdentityVerification::query()->create([
                'provider' => 'myid',
                'user_id' => $userId,
                'status' => UserIdentityVerificationStatusEnum::PENDING,
                'external_id' => $externalId,
                'completion_token_hash' => hash('sha256', $completionToken),
                'completion_token_expires_at' => $acceptedAt->copy()->addSeconds($completionTokenTtl),
                'provider_session_id' => (string) ($sdkPayload['session_id'] ?? ''),
                'requested_at' => $acceptedAt,
                'consent_at' => $acceptedAt,
                'sdk_payload' => $sdkPayload,
            ]);

            MyIdResponse::query()->create([
                'user_id' => $userId,
                'correlation_id' => $correlationId,
                'user_identity_verification_id' => $verification->id,
                'provider' => 'myid',
                'response_type' => MyIdResponse::TYPE_SESSION,
                'endpoint' => '/api/v2/sdk/sessions',
                'http_status' => is_numeric($providerHttpStatus) ? (int) $providerHttpStatus : null,
                'received_at' => $acceptedAt,
                'response_payload' => is_array($providerResponsePayload) ? $providerResponsePayload : $sdkPayload,
            ]);

            $this->recordLegalAcceptances->execute(
                versions: $acceptedVersions,
                context: 'auth',
                verification: $verification,
                metadata: $acceptanceMetadata,
            );

            $verification->setAttribute('completion_token', $completionToken);

            return $verification->load('legalAcceptances.legalDocumentVersion.document');
        });
    }

    /**
     * @param  array<string,mixed>  $payload
     * @return array<string,mixed>
     */
    private function normalizedBoundSessionPayload(array $payload, ?int $userId): array
    {
        $phone = PhoneNormalizer::normalize($payload['phone_number'] ?? null);
        $passData = is_string($payload['pass_data'] ?? null)
            ? strtoupper(trim((string) $payload['pass_data']))
            : '';
        $birthDate = is_string($payload['birth_date'] ?? null)
            ? trim((string) $payload['birth_date'])
            : '';
        $parsedBirthDate = \DateTimeImmutable::createFromFormat('!Y-m-d', $birthDate);

        if ($userId === null
            || $phone === null
            || preg_match('/^[A-Z]{2}[0-9]{7}$/', $passData) !== 1
            || ! $parsedBirthDate instanceof \DateTimeImmutable
            || $parsedBirthDate->format('Y-m-d') !== $birthDate) {
            throw new DomainException(
                message: 'Verified phone and identity details are required to start MyID.',
                status: 422,
                codeKey: 'identity.verification.session_binding_invalid'
            );
        }

        $payload['phone_number'] = $phone;
        $payload['pass_data'] = $passData;
        $payload['birth_date'] = $birthDate;

        return $payload;
    }
}
