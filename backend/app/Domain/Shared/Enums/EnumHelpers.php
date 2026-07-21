<?php

declare(strict_types=1);

namespace App\Domain\Shared\Enums;

trait EnumHelpers
{
    /**
     * @return array<int, int|string>
     */
    public static function values(): array
    {
        return array_map(
            static fn (self $case) => $case->value,
            self::cases(),
        );
    }

    /**
     * @return array<int, array{value:int|string, key:string, label:string}>
     */
    public static function toArray(): array
    {
        return array_map(
            static fn (self $case) => [
                'value' => $case->value,
                'key' => $case->name,
                'label' => $case->label(),
            ],
            self::cases(),
        );
    }
}
