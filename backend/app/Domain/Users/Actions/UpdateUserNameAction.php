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

        // Store an omitted surname as NULL, not '': clients join the two parts
        // with a space, and an empty string would render a trailing space.
        $trimmedLastName = trim($lastName);

        $user->update([
            'first_name' => trim($firstName),
            'last_name' => $trimmedLastName === '' ? null : $trimmedLastName,
        ]);

        return $user->fresh();
    }
}
