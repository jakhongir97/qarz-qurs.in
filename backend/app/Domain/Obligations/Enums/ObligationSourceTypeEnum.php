<?php

declare(strict_types=1);

namespace App\Domain\Obligations\Enums;

use App\Domain\Shared\Enums\EnumHelpers;

enum ObligationSourceTypeEnum: int
{
    use EnumHelpers;

    case DEBT = 1;
    case EXPENSE = 2;
    case EXPENSE_BUNDLE = 3;
    case BORROW_REQUEST = 4;
    case CONSOLIDATION = 5;

    public function label(): string
    {
        return match ($this) {
            self::EXPENSE => 'Expense',
            self::DEBT => 'Debt',
            self::EXPENSE_BUNDLE => 'Expense bundle',
            self::BORROW_REQUEST => 'Borrow request',
            self::CONSOLIDATION => 'Consolidation',
        };
    }
}
