<?php

declare(strict_types=1);

namespace App\Domain\Payments\Support;

use App\Domain\Shared\Support\Money;

final class PayResponseFormatter
{
    /**
     * @param array<string, mixed> $payload
     * @return array<string, mixed>
     */
    public static function format(array $payload): array
    {
        foreach ([
            'requested_amount',
            'total_allocated',
            'amount_left',
            'requested_pay_amount',
            'total_allocated_pay_amount',
            'amount_left_pay_amount',
        ] as $key) {
            if (isset($payload[$key])) {
                $payload[$key] = Money::fromMinor((int) $payload[$key]);
            }
        }

        if (isset($payload['allocations']) && is_array($payload['allocations'])) {
            $payload['allocations'] = array_map(
                static function (array $row): array {
                    foreach (['remaining_before', 'allocate_amount', 'remaining_after'] as $key) {
                        if (isset($row[$key])) {
                            $row[$key] = Money::fromMinor((int) $row[$key]);
                        }
                    }

                    return $row;
                },
                $payload['allocations']
            );
        }

        if (isset($payload['executed']) && is_array($payload['executed'])) {
            $payload['executed'] = array_map(
                static function (array $row): array {
                    foreach ([
                        'amount',
                        'obligation_amount',
                        'obligation_amount_paid',
                        'obligation_remaining',
                    ] as $key) {
                        if (isset($row[$key])) {
                            $row[$key] = Money::fromMinor((int) $row[$key]);
                        }
                    }

                    return $row;
                },
                $payload['executed']
            );
        }

        return $payload;
    }
}
