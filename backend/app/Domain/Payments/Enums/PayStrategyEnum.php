<?php

declare(strict_types=1);

namespace App\Domain\Payments\Enums;

use App\Domain\Shared\Enums\EnumHelpers;

enum PayStrategyEnum: string
{
    use EnumHelpers;

    case OLDEST_FIRST = 'oldest_first';

    public function label(): string
    {
        return match ($this) {
            self::OLDEST_FIRST => 'Oldest first',
        };
    }
}
