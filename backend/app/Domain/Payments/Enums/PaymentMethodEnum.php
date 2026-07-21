<?php

declare(strict_types=1);

namespace App\Domain\Payments\Enums;

use App\Domain\Shared\Enums\EnumHelpers;
use App\Domain\Shared\Exceptions\DomainException;

enum PaymentMethodEnum: string
{
    use EnumHelpers;

    case CASH = 'cash';

    public function label(): string
    {
        return match ($this) {
            self::CASH => 'Cash',
        };
    }

    public static function fromInput(mixed $value): self
    {
        if (! is_string($value) || trim($value) === '') {
            throw new DomainException(
                message: 'A payment method is required.',
                status: 422,
                codeKey: 'payment.method_required',
            );
        }

        $method = self::tryFrom(strtolower(trim($value)));

        if (! $method instanceof self) {
            throw new DomainException(
                message: 'Unsupported payment method.',
                status: 422,
                codeKey: 'payment.method_unsupported',
            );
        }

        return $method;
    }

    /**
     * @return array<string, mixed>
     */
    public function settlementMetadata(): array
    {
        return match ($this) {
            self::CASH => [
                'payment_method' => self::CASH->value,
                'settlement_type' => 'manual_cash',
                'ledger_status' => 'pending_receiver_confirmation',
                'money_movement_status' => 'waiting_for_cash_receiver_confirmation',
                'qarz_qurs_initiated_money_movement' => false,
            ],
        };
    }

    public function executionMessage(): string
    {
        return match ($this) {
            self::CASH => 'Cash payment is waiting for receiver confirmation. No bank transfer was initiated by Qarz-Qurs.',
        };
    }
}
