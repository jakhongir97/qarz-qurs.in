<?php

declare(strict_types=1);

namespace App\Domain\Auth\Actions;

use App\Domain\Auth\Models\PhoneOtpChallenge;
use App\Domain\Auth\Support\PhoneNormalizer;
use App\Domain\Identity\Enums\UserIdentificationStatusEnum;
use App\Domain\Shared\Exceptions\DomainException;
use App\Domain\Users\Enums\UserStatusEnum;
use App\Domain\Users\Models\User;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Str;

final readonly class VerifyPhoneOtpAction
{
    /**
     * @return array{challenge: PhoneOtpChallenge, token: string}
     */
    public function execute(string $phone, string $otp): array
    {
        $normalizedPhone = PhoneNormalizer::normalize($phone);

        if ($normalizedPhone === null) {
            throw new DomainException(
                message: 'Phone number is invalid.',
                status: 422,
                codeKey: 'auth.phone_invalid'
            );
        }

        $result = DB::transaction(function () use ($normalizedPhone, $otp): array {
            /** @var PhoneOtpChallenge|null $challenge */
            $challenge = PhoneOtpChallenge::query()
                ->where('phone', $normalizedPhone)
                ->whereNull('verified_at')
                ->latest('id')
                ->lockForUpdate()
                ->first();

            $maxAttempts = max(1, (int) config('auth_otp.max_attempts', 5));

            if ($challenge && $challenge->attempts >= $maxAttempts) {
                $challenge->forceFill(['expires_at' => now()])->save();

                return ['error' => 'exhausted'];
            }

            if (! $challenge || $challenge->expires_at->isPast()) {
                return ['error' => 'invalid'];
            }

            if (! Hash::check($otp, $challenge->otp_hash)) {
                $challenge->attempts++;

                if ($challenge->attempts >= $maxAttempts) {
                    $challenge->expires_at = now();
                }

                $challenge->save();

                return ['error' => $challenge->attempts >= $maxAttempts ? 'exhausted' : 'invalid'];
            }

            /** @var User $user */
            $user = User::query()->firstOrCreate(
                ['phone' => $normalizedPhone],
                [
                    'status' => UserStatusEnum::ACTIVE,
                    'identification_status' => UserIdentificationStatusEnum::UNVERIFIED,
                ],
            );

            if ($user->status !== UserStatusEnum::ACTIVE) {
                throw new DomainException(
                    message: 'User is not active.',
                    status: 403,
                    codeKey: 'auth.user_inactive'
                );
            }

            $token = Str::random(64);

            $challenge->forceFill([
                'user_id' => $user->id,
                'verified_at' => now(),
                'confirmation_token_hash' => hash('sha256', $token),
            ])->save();

            return [
                'challenge' => $challenge->refresh(),
                'token' => $token,
            ];
        });

        if (($result['error'] ?? null) === 'exhausted') {
            throw new DomainException(
                message: 'Too many invalid OTP attempts. Request a new code.',
                status: 429,
                codeKey: 'auth.otp_attempts_exhausted'
            );
        }

        if (($result['error'] ?? null) === 'invalid') {
            throw new DomainException(
                message: 'Invalid OTP code.',
                status: 422,
                codeKey: 'auth.otp_invalid'
            );
        }

        /** @var array{challenge: PhoneOtpChallenge, token: string} $result */
        return $result;
    }
}
