<?php

declare(strict_types=1);

namespace App\Domain\ExpenseBundles\Enums;

use App\Domain\Shared\Enums\EnumHelpers;

enum ExpenseBundleStatusEnum: int
{
    use EnumHelpers;

    case DRAFT = 1;
    case ACTIVE = 2;
    case SETTLED = 3;

    public function label(): string
    {
        return match ($this) {
            self::DRAFT => 'Draft',
            self::ACTIVE => 'Active',
            self::SETTLED => 'Settled',
        };
    }
}
