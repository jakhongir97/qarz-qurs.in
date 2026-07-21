<?php

declare(strict_types=1);

namespace App\Domain\ObligationConsolidations\Enums;

use App\Domain\Shared\Enums\EnumHelpers;

enum ObligationConsolidationStatusEnum: int
{
    use EnumHelpers;

    case PENDING = 1;
    case ACCEPTED = 2;
    case REJECTED = 3;
    case CANCELLED = 4;
    case EXPIRED = 5;

    public function label(): string
    {
        return match ($this) {
            self::PENDING => 'Pending',
            self::ACCEPTED => 'Accepted',
            self::REJECTED => 'Rejected',
            self::CANCELLED => 'Cancelled',
            self::EXPIRED => 'Expired',
        };
    }
}
