<?php

namespace App\Domain\Users\Enums;

use App\Domain\Shared\Enums\EnumHelpers;

enum UserStatusEnum: int
{
    use EnumHelpers;

    case ACTIVE = 1;
    case BLOCKED = 2;
    case SUSPENDED = 3;
    case DELETED = 4;

    public function label(): string
    {
        return match($this) {
            self::ACTIVE => 'Active',
            self::BLOCKED => 'Blocked',
            self::SUSPENDED => 'Suspended',
            self::DELETED => 'Deleted',
        };
    }
}
