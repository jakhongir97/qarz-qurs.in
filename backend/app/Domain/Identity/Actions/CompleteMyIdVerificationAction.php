<?php

declare(strict_types=1);

namespace App\Domain\Identity\Actions;

use App\Domain\Auth\Support\PhoneNormalizer;
use App\Domain\Identity\Contracts\IdentityVerificationGateway;
use App\Domain\Identity\Enums\UserIdentificationStatusEnum;
use App\Domain\Identity\Enums\UserIdentityVerificationStatusEnum;
use App\Domain\Identity\Exceptions\MyIdRequestException;
use App\Domain\Identity\Models\MyIdResponse;
use App\Domain\Identity\Models\UserIdentityVerification;
use App\Domain\Legal\Models\LegalAcceptance;
use App\Domain\Shared\Exceptions\DomainException;
use App\Domain\Users\Enums\UserStatusEnum;
use App\Domain\Users\Models\User;
use Illuminate\Support\Arr;
use Illuminate\Support\Facades\DB;

final readonly class CompleteMyIdVerificationAction
{
    public function __construct(
        private IdentityVerificationGateway $gateway,
    ) {}

    /**
     * Complete a MyID mobile SDK verification using the one-time code returned by the SDK.
     */
    public function execute(
        UserIdentityVerification $verification,
        string $code,
        ?string $correlationId = null,
    ): UserIdentityVerification {
        $completionBinding = $this->validatedCompletionBinding($verification);

        try {
            $providerPayload = $this->gateway->getData($code, $correlationId);
        } catch (MyIdRequestException $exception) {
            MyIdResponse::query()->create([
                'user_id' => $verification->user_id,
                'correlation_id' => $exception->correlationId() ?? $correlationId,
                'user_identity_verification_id' => $verification->id,
                'provider' => 'myid',
                'response_type' => MyIdResponse::TYPE_VERIFICATION_DATA_FAILED,
                'endpoint' => $exception->endpoint(),
                'http_status' => $exception->httpStatus(),
                'received_at' => now(),
                'response_payload' => $exception->responsePayload(),
            ]);

            throw $exception;
        }

        $receivedAt = now();
        $data = Arr::get($providerPayload, 'data');
        $profile = is_array($data) ? Arr::get($data, 'profile') : null;
        $resolvedProfile = is_array($profile) ? $this->normalizeMyIdProfile($profile) : [];

        if (! is_array($data)) {
            $this->recordRejectedProviderResult(
                verification: $verification,
                correlationId: $correlationId,
                providerPayload: $providerPayload,
                resolvedProfile: $resolvedProfile,
                receivedAt: $receivedAt,
            );

            throw new DomainException(
                message: 'MyID returned an invalid verification response.',
                status: 502,
                codeKey: 'identity.myid.invalid_data_response'
            );
        }

        try {
            $this->assertProviderResultMatchesSession(
                verification: $verification,
                completionBinding: $completionBinding,
                data: $data,
                resolvedProfile: $resolvedProfile,
                providerPayload: $providerPayload,
            );
        } catch (DomainException $exception) {
            $this->recordRejectedProviderResult(
                verification: $verification,
                correlationId: $correlationId,
                providerPayload: $providerPayload,
                resolvedProfile: $resolvedProfile,
                receivedAt: $receivedAt,
            );

            throw $exception;
        }

        MyIdResponse::query()->create([
            'user_id' => $verification->user_id,
            'correlation_id' => $correlationId,
            'user_identity_verification_id' => $verification->id,
            'provider' => 'myid',
            'response_type' => MyIdResponse::TYPE_VERIFICATION_DATA,
            'endpoint' => '/api/v1/sdk/data',
            'received_at' => $receivedAt,
            'response_payload' => $providerPayload,
            'profile_payload' => $resolvedProfile === [] ? null : $resolvedProfile,
        ]);

        return DB::transaction(function () use (
            $verification,
            $completionBinding,
            $data,
            $resolvedProfile,
            $providerPayload,
            $receivedAt
        ): UserIdentityVerification {
            /** @var UserIdentityVerification $lockedVerification */
            $lockedVerification = UserIdentityVerification::query()
                ->lockForUpdate()
                ->findOrFail((int) $verification->id);

            if ($lockedVerification->status !== UserIdentityVerificationStatusEnum::PENDING) {
                throw new DomainException(
                    message: 'Verification is already completed.',
                    status: 409,
                    codeKey: 'identity.verification.already_completed'
                );
            }

            // The request was valid before the provider exchange; do not consume a one-time
            // provider code and then reject solely because the short TTL elapsed in transit.
            if ($this->validatedCompletionBinding($lockedVerification, enforceExpiry: false) !== $completionBinding) {
                throw new DomainException(
                    message: 'Identity verification session is invalid or expired.',
                    status: 409,
                    codeKey: 'identity.verification.session_binding_invalid'
                );
            }

            $lockedUser = $this->resolveVerifiedUser($resolvedProfile, $lockedVerification->user_id);
            if ((int) $lockedUser->id !== $completionBinding['user_id']
                || PhoneNormalizer::normalize($lockedUser->phone) !== $completionBinding['phone_number']) {
                throw new DomainException(
                    message: 'Identity verification session is invalid or expired.',
                    status: 409,
                    codeKey: 'identity.verification.session_binding_invalid'
                );
            }

            $completedAt = $receivedAt;

            $firstName = $this->firstNonEmptyString(
                Arr::get($resolvedProfile, 'first_name'),
                Arr::get($resolvedProfile, 'name_first'),
                Arr::get($resolvedProfile, 'surname_name_lat.first_name'),
                Arr::get($resolvedProfile, 'fio.first_name')
            );
            $lastName = $this->firstNonEmptyString(
                Arr::get($resolvedProfile, 'last_name'),
                Arr::get($resolvedProfile, 'surname'),
                Arr::get($resolvedProfile, 'surname_name_lat.last_name'),
                Arr::get($resolvedProfile, 'fio.last_name')
            );
            $middleName = $this->firstNonEmptyString(
                Arr::get($resolvedProfile, 'middle_name'),
                Arr::get($resolvedProfile, 'patronymic'),
                Arr::get($resolvedProfile, 'fio.middle_name')
            );
            $phone = $this->normalizePhone(
                Arr::get($resolvedProfile, 'phone'),
                Arr::get($resolvedProfile, 'phone_number'),
                Arr::get($resolvedProfile, 'mobile_phone')
            );

            if ($firstName !== null) {
                $lockedUser->first_name = $firstName;
            }

            if ($lastName !== null) {
                $lockedUser->last_name = $lastName;
            }

            $lockedUser->middle_name = $middleName;
            if ($lockedUser->phone === null && $phone !== null) {
                $lockedUser->phone = $phone;
            }

            $lockedUser->pinfl = $this->firstNonEmptyString(
                Arr::get($resolvedProfile, 'pinfl'),
                Arr::get($resolvedProfile, 'passport_data.pinfl')
            );
            $lockedUser->date_of_birth = $this->normalizeDate(
                Arr::get($resolvedProfile, 'date_of_birth'),
                Arr::get($resolvedProfile, 'birth_date')
            );
            $lockedUser->gender = $this->firstNonEmptyString(
                Arr::get($resolvedProfile, 'gender'),
                Arr::get($resolvedProfile, 'sex')
            );
            $lockedUser->identification_status = UserIdentificationStatusEnum::VERIFIED;
            $lockedUser->identification_provider = 'myid';
            $lockedUser->identified_at = $completedAt;
            $lockedUser->identity_profile = $resolvedProfile === [] ? null : $resolvedProfile;
            $lockedUser->save();

            $comparisonValue = Arr::get($data, 'comparison_value');

            $lockedVerification->user_id = (int) $lockedUser->id;
            $lockedVerification->status = UserIdentityVerificationStatusEnum::SUCCEEDED;
            $lockedVerification->result_code = 'SUCCESS';
            $lockedVerification->comparison_value = is_numeric($comparisonValue) ? (string) $comparisonValue : null;
            $lockedVerification->completed_at = $completedAt;
            $lockedVerification->failed_at = null;
            $lockedVerification->consent_at ??= $completedAt;
            $lockedVerification->completion_token_hash = null;
            $lockedVerification->completion_token_expires_at = null;
            $lockedVerification->profile_payload = $resolvedProfile === [] ? null : $resolvedProfile;
            $lockedVerification->provider_payload = $providerPayload;
            $lockedVerification->save();

            MyIdResponse::query()
                ->where('user_identity_verification_id', $lockedVerification->id)
                ->whereNull('user_id')
                ->update(['user_id' => $lockedUser->id]);

            LegalAcceptance::query()
                ->where('user_identity_verification_id', $lockedVerification->id)
                ->whereNull('user_id')
                ->update(['user_id' => $lockedUser->id]);

            return $lockedVerification->refresh()->load('user', 'legalAcceptances.legalDocumentVersion.document');
        });
    }

    /**
     * @return array{user_id:int,phone_number:string,pass_data:string,birth_date:string,provider_session_hash:string}
     */
    private function validatedCompletionBinding(
        UserIdentityVerification $verification,
        bool $enforceExpiry = true,
    ): array
    {
        $sdkPayload = is_array($verification->sdk_payload) ? $verification->sdk_payload : [];
        $binding = Arr::get($sdkPayload, '_completion_binding');
        $binding = is_array($binding) ? $binding : [];
        $providerSessionId = trim((string) ($verification->provider_session_id ?? ''));
        $boundUserId = is_numeric($binding['user_id'] ?? null) ? (int) $binding['user_id'] : 0;
        $boundPhone = PhoneNormalizer::normalize($binding['phone_number'] ?? null);
        $boundPassData = $this->normalizePassData($binding['pass_data'] ?? null);
        $boundBirthDate = $this->normalizeDate($binding['birth_date'] ?? null);
        $boundSessionHash = is_string($binding['provider_session_hash'] ?? null)
            ? trim((string) $binding['provider_session_hash'])
            : '';

        if ($verification->provider !== 'myid'
            || $verification->status !== UserIdentityVerificationStatusEnum::PENDING
            || $verification->completion_token_hash === null
            || $verification->completion_token_expires_at === null
            || ($enforceExpiry && $verification->completion_token_expires_at->isPast())
            || $verification->user_id === null
            || (int) $verification->user_id !== $boundUserId
            || $boundPhone === null
            || $boundPassData === null
            || $boundBirthDate === null
            || $providerSessionId === ''
            || strlen($boundSessionHash) !== 64
            || ! hash_equals($boundSessionHash, hash('sha256', $providerSessionId))) {
            throw new DomainException(
                message: 'Identity verification session is invalid or expired.',
                status: 409,
                codeKey: 'identity.verification.session_binding_invalid'
            );
        }

        /** @var User|null $phoneVerifiedUser */
        $phoneVerifiedUser = User::query()->find((int) $verification->user_id);
        if (! $phoneVerifiedUser instanceof User
            || $phoneVerifiedUser->status !== UserStatusEnum::ACTIVE
            || PhoneNormalizer::normalize($phoneVerifiedUser->phone) !== $boundPhone) {
            throw new DomainException(
                message: 'Identity verification session is invalid or expired.',
                status: 409,
                codeKey: 'identity.verification.session_binding_invalid'
            );
        }

        return [
            'user_id' => $boundUserId,
            'phone_number' => $boundPhone,
            'pass_data' => $boundPassData,
            'birth_date' => $boundBirthDate,
            'provider_session_hash' => $boundSessionHash,
        ];
    }

    /**
     * @param  array{user_id:int,phone_number:string,pass_data:string,birth_date:string,provider_session_hash:string}  $completionBinding
     * @param  array<string,mixed>  $data
     * @param  array<string,mixed>  $resolvedProfile
     * @param  array<string,mixed>  $providerPayload
     */
    private function assertProviderResultMatchesSession(
        UserIdentityVerification $verification,
        array $completionBinding,
        array $data,
        array $resolvedProfile,
        array $providerPayload,
    ): void {
        $actualPassData = $this->normalizedProviderValues([
            Arr::get($data, 'pass_data'),
            Arr::get($data, 'passport_data.pass_data'),
            Arr::get($data, 'doc_data.pass_data'),
            Arr::get($resolvedProfile, 'pass_data'),
        ], fn (mixed $value): ?string => $this->normalizePassData($value));
        $actualBirthDate = $this->normalizedProviderValues([
            Arr::get($data, 'birth_date'),
            Arr::get($data, 'date_birth'),
            Arr::get($data, 'date_of_birth'),
            Arr::get($resolvedProfile, 'birth_date'),
            Arr::get($resolvedProfile, 'date_of_birth'),
            Arr::get($resolvedProfile, 'date_birth'),
        ], fn (mixed $value): ?string => $this->normalizeDate($value));
        $actualPhone = $this->normalizedProviderValues([
            Arr::get($data, 'phone'),
            Arr::get($data, 'phone_number'),
            Arr::get($resolvedProfile, 'phone'),
            Arr::get($resolvedProfile, 'phone_number'),
            Arr::get($resolvedProfile, 'mobile_phone'),
        ], static fn (mixed $value): ?string => PhoneNormalizer::normalize($value));
        $actualProviderSessionId = $this->normalizedProviderValues([
            Arr::get($providerPayload, 'session_id'),
            Arr::get($data, 'session_id'),
            Arr::get($data, 'provider_session_id'),
        ], static function (mixed $value): ?string {
            if (! is_string($value) || trim($value) === '') {
                return null;
            }

            return hash('sha256', trim($value));
        });

        $matches = $this->providerValuesMatch($actualPassData, $completionBinding['pass_data'], required: true)
            && $this->providerValuesMatch($actualBirthDate, $completionBinding['birth_date'], required: true)
            && $this->providerValuesMatch($actualPhone, $completionBinding['phone_number'])
            && $this->providerValuesMatch($actualProviderSessionId, $completionBinding['provider_session_hash']);

        if (! $matches || (int) $verification->user_id !== $completionBinding['user_id']) {
            throw new DomainException(
                message: 'MyID result does not match the verified session details.',
                status: 409,
                codeKey: 'identity.verification.session_mismatch'
            );
        }
    }

    /**
     * Return null when the provider supplied a non-empty but invalid value.
     *
     * @param  array<int,mixed>  $values
     * @param  callable(mixed):?string  $normalizer
     * @return array<int,string>|null
     */
    private function normalizedProviderValues(array $values, callable $normalizer): ?array
    {
        $normalized = [];

        foreach ($values as $value) {
            if ($value === null || (is_string($value) && trim($value) === '')) {
                continue;
            }

            $candidate = $normalizer($value);
            if ($candidate === null) {
                return null;
            }

            $normalized[] = $candidate;
        }

        return array_values(array_unique($normalized));
    }

    /** @param array<int,string>|null $values */
    private function providerValuesMatch(?array $values, string $expected, bool $required = false): bool
    {
        if ($values === null || ($required && $values === [])) {
            return false;
        }

        foreach ($values as $value) {
            if (! hash_equals($expected, $value)) {
                return false;
            }
        }

        return true;
    }

    /**
     * @param  array<string,mixed>  $providerPayload
     * @param  array<string,mixed>  $resolvedProfile
     */
    private function recordRejectedProviderResult(
        UserIdentityVerification $verification,
        ?string $correlationId,
        array $providerPayload,
        array $resolvedProfile,
        \DateTimeInterface $receivedAt,
    ): void {
        MyIdResponse::query()->create([
            'user_id' => $verification->user_id,
            'correlation_id' => $correlationId,
            'user_identity_verification_id' => $verification->id,
            'provider' => 'myid',
            'response_type' => MyIdResponse::TYPE_VERIFICATION_DATA_FAILED,
            'endpoint' => '/api/v1/sdk/data',
            'http_status' => 200,
            'received_at' => $receivedAt,
            'response_payload' => $providerPayload,
            'profile_payload' => $resolvedProfile === [] ? null : $resolvedProfile,
        ]);
    }

    /**
     * @param  array<string,mixed>  $resolvedProfile
     */
    private function resolveVerifiedUser(array $resolvedProfile, ?int $preferredUserId = null): User
    {
        $pinfl = $this->firstNonEmptyString(
            Arr::get($resolvedProfile, 'pinfl'),
            Arr::get($resolvedProfile, 'passport_data.pinfl')
        );
        $phone = $this->normalizePhone(
            Arr::get($resolvedProfile, 'phone'),
            Arr::get($resolvedProfile, 'phone_number'),
            Arr::get($resolvedProfile, 'mobile_phone')
        );

        if ($pinfl === null) {
            throw new DomainException(
                message: 'PINFL is required for successful MyID verification.',
                status: 422,
                codeKey: 'identity.profile.pinfl_required'
            );
        }

        if ($preferredUserId !== null) {
            /** @var User $user */
            $user = User::query()
                ->lockForUpdate()
                ->findOrFail($preferredUserId);

            /** @var User|null $existingPinflUser */
            $existingPinflUser = User::query()
                ->lockForUpdate()
                ->wherePinfl($pinfl)
                ->whereKeyNot($user->id)
                ->first();

            if ($existingPinflUser) {
                throw new DomainException(
                    message: 'PINFL is already linked to another user.',
                    status: 409,
                    codeKey: 'identity.profile.pinfl_already_linked'
                );
            }

            if ($user->status !== UserStatusEnum::ACTIVE) {
                throw new DomainException(
                    message: 'User is not active.',
                    status: 403,
                    codeKey: 'auth.user_inactive'
                );
            }

            return $user;
        }

        /** @var User|null $user */
        $user = User::query()
            ->lockForUpdate()
            ->wherePinfl($pinfl)
            ->first();

        if (! $user && $phone !== null) {
            /** @var User|null $user */
            $user = User::query()
                ->lockForUpdate()
                ->where('phone', $phone)
                ->first();
        }

        if (! $user) {
            /** @var User $user */
            $user = User::query()->create([
                'phone' => null,
                'status' => UserStatusEnum::ACTIVE,
                'identification_status' => UserIdentificationStatusEnum::UNVERIFIED,
                'pinfl' => $pinfl,
            ]);
        }

        if ($user->status !== UserStatusEnum::ACTIVE) {
            throw new DomainException(
                message: 'User is not active.',
                status: 403,
                codeKey: 'auth.user_inactive'
            );
        }

        return $user;
    }

    private function firstNonEmptyString(mixed ...$values): ?string
    {
        foreach ($values as $value) {
            if (! is_string($value)) {
                continue;
            }

            $trimmed = trim($value);
            if ($trimmed !== '') {
                return $trimmed;
            }
        }

        return null;
    }

    private function normalizePhone(mixed ...$values): ?string
    {
        foreach ($values as $value) {
            if (! is_string($value)) {
                continue;
            }

            $digits = preg_replace('/\D+/', '', $value);
            if (! is_string($digits) || $digits === '') {
                continue;
            }

            if (str_starts_with($digits, '998') && strlen($digits) === 12) {
                return $digits;
            }

            if (strlen($digits) === 9) {
                return '998'.$digits;
            }
        }

        return null;
    }

    private function normalizePassData(mixed $value): ?string
    {
        if (! is_string($value)) {
            return null;
        }

        $normalized = strtoupper((string) preg_replace('/\s+/', '', trim($value)));

        return preg_match('/^[A-Z]{2}[0-9]{7}$/', $normalized) === 1
            ? $normalized
            : null;
    }

    private function normalizeDate(mixed ...$values): ?string
    {
        foreach ($values as $value) {
            if (! is_string($value)) {
                continue;
            }

            $trimmed = trim($value);
            if ($trimmed === '') {
                continue;
            }

            foreach (['Y-m-d', 'd.m.Y', 'd/m/Y'] as $format) {
                $date = \DateTimeImmutable::createFromFormat('!'.$format, $trimmed);
                if ($date instanceof \DateTimeImmutable && $date->format($format) === $trimmed) {
                    return $date->format('Y-m-d');
                }
            }
        }

        return null;
    }

    /**
     * @param  array<string,mixed>  $profile
     * @return array<string,mixed>
     */
    private function normalizeMyIdProfile(array $profile): array
    {
        $commonData = Arr::get($profile, 'common_data');
        $docData = Arr::get($profile, 'doc_data');
        $contacts = Arr::get($profile, 'contacts');
        $commonData = is_array($commonData) ? $commonData : [];
        $docData = is_array($docData) ? $docData : [];
        $contacts = is_array($contacts) ? $contacts : [];

        $normalized = [
            'first_name' => $this->firstNonEmptyString(
                Arr::get($profile, 'first_name'),
                Arr::get($profile, 'name'),
                Arr::get($commonData, 'first_name'),
                Arr::get($commonData, 'name'),
                Arr::get($docData, 'first_name'),
                Arr::get($docData, 'name')
            ),
            'last_name' => $this->firstNonEmptyString(
                Arr::get($profile, 'last_name'),
                Arr::get($profile, 'surname'),
                Arr::get($commonData, 'last_name'),
                Arr::get($commonData, 'surname'),
                Arr::get($docData, 'last_name'),
                Arr::get($docData, 'surname')
            ),
            'middle_name' => $this->firstNonEmptyString(
                Arr::get($profile, 'middle_name'),
                Arr::get($profile, 'patronymic'),
                Arr::get($commonData, 'middle_name'),
                Arr::get($commonData, 'patronymic'),
                Arr::get($docData, 'middle_name'),
                Arr::get($docData, 'patronymic')
            ),
            'pinfl' => $this->firstNonEmptyString(
                Arr::get($profile, 'pinfl'),
                Arr::get($commonData, 'pinfl'),
                Arr::get($docData, 'pinfl')
            ),
            'birth_date' => $this->firstNonEmptyString(
                Arr::get($profile, 'birth_date'),
                Arr::get($profile, 'date_birth'),
                Arr::get($commonData, 'birth_date'),
                Arr::get($commonData, 'date_birth'),
                Arr::get($docData, 'birth_date'),
                Arr::get($docData, 'date_birth')
            ),
            'gender' => $this->firstNonEmptyString(
                Arr::get($profile, 'gender'),
                Arr::get($profile, 'sex'),
                Arr::get($commonData, 'gender'),
                Arr::get($commonData, 'sex'),
                Arr::get($docData, 'gender'),
                Arr::get($docData, 'sex')
            ),
            'phone' => $this->firstNonEmptyString(
                Arr::get($profile, 'phone'),
                Arr::get($profile, 'phone_number'),
                Arr::get($profile, 'mobile_phone'),
                Arr::get($contacts, 'phone')
            ),
            'pass_data' => $this->firstNonEmptyString(
                Arr::get($profile, 'pass_data'),
                Arr::get($docData, 'pass_data'),
                Arr::get($docData, 'passport_number'),
                Arr::get($docData, 'document_number')
            ),
        ];

        $normalized = array_filter(
            $normalized,
            static fn (mixed $value): bool => ! ($value === null || $value === '')
        );

        return array_merge($profile, $normalized);
    }
}
