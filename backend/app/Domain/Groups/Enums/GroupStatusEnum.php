<?php

declare(strict_types=1);

namespace App\Domain\Groups\Enums;

use App\Domain\Shared\Enums\EnumHelpers;

enum GroupStatusEnum: int
{
    use EnumHelpers;

    case ACTIVE = 1;
    case ARCHIVED = 2;

    public function label(): string
    {
        return match ($this) {
            self::ACTIVE => 'Active',
            self::ARCHIVED => 'Archived',
        };
    }
}
