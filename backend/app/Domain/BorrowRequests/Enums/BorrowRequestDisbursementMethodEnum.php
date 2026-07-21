<?php

declare(strict_types=1);

namespace App\Domain\BorrowRequests\Enums;

use App\Domain\Shared\Enums\EnumHelpers;

enum BorrowRequestDisbursementMethodEnum: int
{
    use EnumHelpers;

    case CASH = 1;
    case ONLINE_TRANSFER = 2;

    public function label(): string
    {
        return match ($this) {
            self::CASH => 'Cash',
            self::ONLINE_TRANSFER => 'Online transfer',
        };
    }
}
