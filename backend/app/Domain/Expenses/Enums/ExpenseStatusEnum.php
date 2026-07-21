<?php

namespace App\Domain\Expenses\Enums;

use App\Domain\Shared\Enums\EnumHelpers;

enum ExpenseStatusEnum: int
{
    use EnumHelpers;

    case DRAFT = 1;     // created, editable
    case ACTIVE = 2;    // shares locked, payments allowed
    case SETTLED = 3;   // all shares fully paid (automatic)
    case CLOSED = 4;    // manually closed by creator
    case PARTIALLY_ACCEPTED = 5; // some non-creator participants accepted, others did not
    case APPROVAL_PENDING = 6;   // finalized and waiting for participant decisions
    case REJECTED = 7;           // all non-creator participants rejected

    public function label(): string
    {
        return match ($this) {
            self::DRAFT => 'Draft',
            self::ACTIVE => 'Active',
            self::SETTLED => 'Settled',
            self::CLOSED => 'Closed',
            self::PARTIALLY_ACCEPTED => 'Partially accepted',
            self::APPROVAL_PENDING => 'Approval pending',
            self::REJECTED => 'Rejected',
        };
    }
}
