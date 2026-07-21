<?php

declare(strict_types=1);

namespace App\Domain\Debts\Enums;

use App\Domain\Shared\Enums\EnumHelpers;

enum DebtStatusEnum: int
{
    use EnumHelpers;

    case DRAFT = 1;
    case ACTIVE = 2;
    case SETTLED = 3;
    case CANCELLED = 4; // optional for later
    case PARTIALLY_ACCEPTED = 5;
    case APPROVAL_PENDING = 6;
    case REJECTED = 7;

    public function label(): string
    {
        return match ($this) {
            self::DRAFT => 'Draft',
            self::ACTIVE => 'Active',
            self::SETTLED => 'Settled',
            self::CANCELLED => 'Cancelled',
            self::PARTIALLY_ACCEPTED => 'Partially accepted',
            self::APPROVAL_PENDING => 'Approval pending',
            self::REJECTED => 'Rejected',
        };
    }
}
