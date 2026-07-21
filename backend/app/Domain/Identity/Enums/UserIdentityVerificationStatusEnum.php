<?php

declare(strict_types=1);

namespace App\Domain\Identity\Enums;

use App\Domain\Shared\Enums\EnumHelpers;

enum UserIdentityVerificationStatusEnum: int
{
    use EnumHelpers;

    case PENDING = 1;
    case SUCCEEDED = 2;
    case FAILED = 3;
    case CANCELLED = 4;

    public function label(): string
    {
        return match ($this) {
            self::PENDING => 'Pending',
            self::SUCCEEDED => 'Succeeded',
            self::FAILED => 'Failed',
            self::CANCELLED => 'Cancelled',
        };
    }
}
