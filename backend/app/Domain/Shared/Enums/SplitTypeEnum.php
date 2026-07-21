<?php

declare(strict_types=1);

namespace App\Domain\Shared\Enums;

enum SplitTypeEnum: int
{
    use EnumHelpers;

    case EQUAL = 1;
    case CUSTOM = 2;

    public function label(): string
    {
        return match ($this) {
            self::EQUAL => 'Equal split',
            self::CUSTOM => 'Custom split',
        };
    }
}
