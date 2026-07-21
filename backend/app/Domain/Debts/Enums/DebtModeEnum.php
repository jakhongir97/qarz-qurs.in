<?php

declare(strict_types=1);

namespace App\Domain\Debts\Enums;

use App\Domain\Shared\Enums\EnumHelpers;

enum DebtModeEnum: int
{
    use EnumHelpers;

    /**
     * Members give money to borrower.
     * No repayment is expected.
     */
    case COLLECT_ONLY = 1;

    /**
     * Members give money to borrower.
     * Borrower must return exact amounts.
     */
    case REPAY_EXACT = 2;

    public function label(): string
    {
        return match ($this) {
            self::COLLECT_ONLY => 'Collect only',
            self::REPAY_EXACT => 'Repay exact',
        };
    }
}
