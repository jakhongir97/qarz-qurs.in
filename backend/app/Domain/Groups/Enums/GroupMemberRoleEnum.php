<?php

namespace App\Domain\Groups\Enums;

use App\Domain\Shared\Enums\EnumHelpers;

enum GroupMemberRoleEnum : int
{
    use EnumHelpers;

    case OWNER = 1;
    case ADMIN = 2;
    case MEMBER = 3;

    public function label(): string
    {
        return match($this) {
            self::OWNER => 'Owner',
            self::ADMIN => 'Admin',
            self::MEMBER => 'Member',
        };
    }

    public function canManageGroup(): bool
    {
        return match ($this) {
            self::OWNER, self::ADMIN => true,
            self::MEMBER => false,
        };
    }

    public function canInviteMembers(): bool
    {
        return match ($this) {
            self::OWNER, self::ADMIN => true,
            self::MEMBER => false,
        };
    }
}
