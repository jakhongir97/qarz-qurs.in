<?php

declare(strict_types=1);

namespace App\Domain\Debts\Enums;

use App\Domain\Shared\Enums\EnumHelpers;

enum DebtParticipantStatusEnum: int
{
    use EnumHelpers;

    case PENDING = 1;
    case FULFILLED = 2;
    case ACCEPTED = 3;
    case REJECTED = 4;

    public function label(): string
    {
        return match ($this) {
            self::PENDING => 'Pending',
            self::FULFILLED => 'Fulfilled',
            self::ACCEPTED => 'Accepted',
            self::REJECTED => 'Rejected',
        };
    }
}
