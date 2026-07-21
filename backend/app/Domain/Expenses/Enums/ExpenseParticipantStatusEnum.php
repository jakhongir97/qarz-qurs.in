<?php

declare(strict_types=1);

namespace App\Domain\Expenses\Enums;

use App\Domain\Shared\Enums\EnumHelpers;

enum ExpenseParticipantStatusEnum: int
{
    use EnumHelpers;

    case PENDING = 1;
    case ACCEPTED = 2;
    case REJECTED = 3;

    public function label(): string
    {
        return match ($this) {
            self::PENDING => 'Pending',
            self::ACCEPTED => 'Accepted',
            self::REJECTED => 'Rejected',
        };
    }
}
