<?php

declare(strict_types=1);

namespace App\Domain\Users\Enums;

use App\Domain\Shared\Enums\EnumHelpers;

enum UserBalanceTypeEnum: string
{
    use EnumHelpers;

    case PAY = 'pay';
    case RECEIVE = 'receive';

    public function label(): string
    {
        return match ($this) {
            self::PAY => 'Pay',
            self::RECEIVE => 'Receive',
        };
    }
}
