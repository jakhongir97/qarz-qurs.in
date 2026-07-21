<?php

declare(strict_types=1);

namespace App\Domain\Payments\Enums;

use App\Domain\Shared\Enums\EnumHelpers;

enum CashPaymentRequestStatusEnum: int
{
    use EnumHelpers;

    case PENDING = 1;
    case CONFIRMED = 2;
    case CANCELLED = 3;
    case DISPUTED = 4;
    case EXPIRED = 5;

    public function label(): string
    {
        return match ($this) {
            self::PENDING => 'Pending receiver confirmation',
            self::CONFIRMED => 'Confirmed',
            self::CANCELLED => 'Cancelled',
            self::DISPUTED => 'Disputed',
            self::EXPIRED => 'Expired',
        };
    }
}
