<?php

declare(strict_types=1);

namespace App\Domain\Shared\Enums;

enum ScopeTypeEnum: int
{
    use EnumHelpers;

    case GROUP = 1;
    case PAIR = 2;

    public function label(): string
    {
        return match ($this) {
            self::GROUP => 'Group',
            self::PAIR => 'Pair',
        };
    }
}
