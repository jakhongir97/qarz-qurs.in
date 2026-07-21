<?php

declare(strict_types=1);

namespace App\Domain\Obligations\Enums;

use App\Domain\Shared\Enums\EnumHelpers;

enum ObligationStatusEnum: int
{
    use EnumHelpers;

    case OPEN = 1;
    case SETTLED = 2;
    case CLOSED = 3;

    public function label(): string
    {
        return match ($this) {
            self::OPEN => 'Open',
            self::SETTLED => 'Settled',
            self::CLOSED => 'Closed',
        };
    }
}
