<?php

namespace App\Domain\Groups\Enums;

use App\Domain\Shared\Enums\EnumHelpers;

enum GroupMemberStatusEnum: int
{
    use EnumHelpers;

    case INVITED = 1;
    case ACTIVE = 2;
    case LEFT = 3;
    case REMOVED = 4;

    public function label(): string
    {
        return match($this) {
            self::INVITED => 'INVITED',
            self::ACTIVE => 'Active',
            self::LEFT => 'Left',
            self::REMOVED => 'Removed',
        };
    }

    public function isActive(): bool
    {
        return $this === self::ACTIVE;
    }

    public function isTerminal(): bool
    {
        return match ($this) {
            self::LEFT, self::REMOVED => true,
            self::INVITED, self::ACTIVE => false,
        };
    }
}
