<?php

declare(strict_types=1);

namespace App\Domain\BorrowRequests\Enums;

use App\Domain\Shared\Enums\EnumHelpers;

enum BorrowRequestStatusEnum: int
{
    use EnumHelpers;

    case PENDING = 1;
    case REJECTED = 2;
    case APPROVED_AWAITING_DISBURSEMENT = 3;
    case DISBURSEMENT_IN_PROGRESS = 4;
    case FAILED_RETRYABLE = 5;
    case FUNDED = 6;
    case SETTLED = 7;
    case CANCELLED = 8;
    case DISPUTED = 9;

    public function label(): string
    {
        return match ($this) {
            self::PENDING => 'Pending',
            self::REJECTED => 'Rejected',
            self::APPROVED_AWAITING_DISBURSEMENT => 'Approved awaiting disbursement',
            self::DISBURSEMENT_IN_PROGRESS => 'Disbursement in progress',
            self::FAILED_RETRYABLE => 'Failed retryable',
            self::FUNDED => 'Funded',
            self::SETTLED => 'Settled',
            self::CANCELLED => 'Cancelled',
            self::DISPUTED => 'Disputed',
        };
    }
}
