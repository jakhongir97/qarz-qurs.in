<?php

declare(strict_types=1);

namespace App\Domain\BorrowRequests\Enums;

use App\Domain\Shared\Enums\EnumHelpers;

enum BorrowRequestDisbursementStatusEnum: int
{
    use EnumHelpers;

    case STARTED = 1;
    case CASH_HANDED_OVER = 2;
    case SUCCEEDED = 3;
    case FAILED = 4;
    case CANCELLED = 5;
    case DISPUTED = 6;

    public function label(): string
    {
        return match ($this) {
            self::STARTED => 'Started',
            self::CASH_HANDED_OVER => 'Cash handed over',
            self::SUCCEEDED => 'Succeeded',
            self::FAILED => 'Failed',
            self::CANCELLED => 'Cancelled',
            self::DISPUTED => 'Disputed',
        };
    }
}
