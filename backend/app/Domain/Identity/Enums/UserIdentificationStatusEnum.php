<?php

declare(strict_types=1);

namespace App\Domain\Identity\Enums;

use App\Domain\Shared\Enums\EnumHelpers;

enum UserIdentificationStatusEnum: int
{
    use EnumHelpers;

    case UNVERIFIED = 1;
    case VERIFIED = 2;

    public function label(): string
    {
        return match ($this) {
            self::UNVERIFIED => 'Unverified',
            self::VERIFIED => 'Verified',
        };
    }
}
