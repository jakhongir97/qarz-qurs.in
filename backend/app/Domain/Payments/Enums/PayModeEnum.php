<?php

declare(strict_types=1);

namespace App\Domain\Payments\Enums;

use App\Domain\Shared\Enums\EnumHelpers;

enum PayModeEnum: string
{
    use EnumHelpers;

    case ALL = 'all';
    case TARGET = 'target';

    public function label(): string
    {
        return match ($this) {
            self::ALL => 'Pay all',
            self::TARGET => 'Targeted pay',
        };
    }
}
