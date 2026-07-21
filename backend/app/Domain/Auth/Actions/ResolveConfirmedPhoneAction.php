<?php

declare(strict_types=1);

namespace App\Domain\Auth\Actions;

use App\Domain\Auth\Models\PhoneOtpChallenge;
use App\Domain\Auth\Support\PhoneNormalizer;
use App\Domain\Shared\Exceptions\DomainException;
use App\Domain\Users\Enums\UserStatusEnum;

final readonly class ResolveConfirmedPhoneAction
{
    public function execute(string $phone, string $token): PhoneOtpChallenge
    {
        $normalizedPhone = PhoneNormalizer::normalize($phone);

        if ($normalizedPhone === null) {
            throw new DomainException(
                message: 'Phone number is invalid.',
                status: 422,
                codeKey: 'auth.phone_invalid'
            );
        }

        /** @var PhoneOtpChallenge|null $challenge */
        $challenge = PhoneOtpChallenge::query()
            ->with('user')
            ->where('phone', $normalizedPhone)
            ->where('confirmation_token_hash', hash('sha256', $token))
            ->whereNotNull('verified_at')
            ->where('expires_at', '>', now())
            ->latest('id')
            ->first();

        if (! $challenge || ! $challenge->user) {
            throw new DomainException(
                message: 'Phone number must be confirmed before starting MyID.',
                status: 422,
                codeKey: 'auth.phone_confirmation_required'
            );
        }

        if ($challenge->user->status !== UserStatusEnum::ACTIVE) {
            throw new DomainException(
                message: 'User is not active.',
                status: 403,
                codeKey: 'auth.user_inactive'
            );
        }

        return $challenge;
    }
}
