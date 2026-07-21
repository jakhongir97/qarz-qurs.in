<?php

declare(strict_types=1);

namespace App\Domain\Users\Actions;

use App\Domain\Identity\Enums\UserIdentificationStatusEnum;
use App\Domain\Shared\Exceptions\DomainException;
use App\Domain\Users\Models\User;

final class UpdateUserNameAction
{
    /**
     * Update authenticated user's first and last name.
     */
    public function execute(int $userId, string $firstName, string $lastName): User
    {
        /** @var User $user */
        $user = User::query()->findOrFail($userId);

        if ($user->identification_status === UserIdentificationStatusEnum::VERIFIED) {
            throw new DomainException(
                message: 'Verified legal name cannot be changed manually.',
                status: 409,
                codeKey: 'identity.name_locked'
            );
        }

        $user->update([
            'first_name' => $firstName,
            'last_name' => $lastName,
        ]);

        return $user->fresh();
    }
}
