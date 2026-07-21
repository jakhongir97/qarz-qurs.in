<?php

declare(strict_types=1);

namespace App\Domain\Payments\Support;

use App\Domain\Payments\Enums\PayModeEnum;
use App\Domain\Payments\Enums\PayStrategyEnum;
use App\Domain\Payments\Enums\PaymentMethodEnum;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;
use Illuminate\Support\Facades\Crypt;
use Throwable;

final class PayReviewToken
{
    /**
     * @param array<string, mixed>|null $target
     * @param array<string, mixed> $preview
     * @return array{review_token:string,review_expires_at:string}
     */
    public function issue(
        int $actorId,
        ScopeTypeEnum $scopeType,
        int $scopeId,
        PayModeEnum $mode,
        ?array $target,
        ?int $requestedAmountMinor,
        int $resolvedSourceAmountMinor,
        int $resolvedPayAmountMinor,
        string $payCurrencyCode,
        ?string $sourceCurrencyCode,
        ?string $fxRate,
        PayStrategyEnum $strategy,
        PaymentMethodEnum $paymentMethod,
        array $preview,
    ): array {
        $expiresAt = now()->addSeconds($this->ttlSeconds());
        $payload = [
            'version' => 1,
            'input_hash' => $this->inputHash(
                actorId: $actorId,
                scopeType: $scopeType,
                scopeId: $scopeId,
                mode: $mode,
                target: $target,
                requestedAmountMinor: $requestedAmountMinor,
                resolvedSourceAmountMinor: $resolvedSourceAmountMinor,
                resolvedPayAmountMinor: $resolvedPayAmountMinor,
                payCurrencyCode: $payCurrencyCode,
                sourceCurrencyCode: $sourceCurrencyCode,
                fxRate: $fxRate,
                strategy: $strategy,
                paymentMethod: $paymentMethod,
            ),
            'state_hash' => $this->stateHash($preview),
            'expires_at' => $expiresAt->getTimestamp(),
        ];

        return [
            'review_token' => Crypt::encryptString($this->encode($payload)),
            'review_expires_at' => $expiresAt->toIso8601String(),
        ];
    }

    /**
     * @param array<string, mixed>|null $target
     * @param array<string, mixed> $preview
     */
    public function assertCurrent(
        string $token,
        int $actorId,
        ScopeTypeEnum $scopeType,
        int $scopeId,
        PayModeEnum $mode,
        ?array $target,
        ?int $requestedAmountMinor,
        int $resolvedSourceAmountMinor,
        int $resolvedPayAmountMinor,
        string $payCurrencyCode,
        ?string $sourceCurrencyCode,
        ?string $fxRate,
        PayStrategyEnum $strategy,
        PaymentMethodEnum $paymentMethod,
        array $preview,
    ): void {
        $payload = $this->decrypt($token);

        if ((int) ($payload['expires_at'] ?? 0) <= now()->getTimestamp()) {
            $this->reject('Payment review expired. Review the payment again.', 'payment.review_expired');
        }

        $expectedInputHash = $this->inputHash(
            actorId: $actorId,
            scopeType: $scopeType,
            scopeId: $scopeId,
            mode: $mode,
            target: $target,
            requestedAmountMinor: $requestedAmountMinor,
            resolvedSourceAmountMinor: $resolvedSourceAmountMinor,
            resolvedPayAmountMinor: $resolvedPayAmountMinor,
            payCurrencyCode: $payCurrencyCode,
            sourceCurrencyCode: $sourceCurrencyCode,
            fxRate: $fxRate,
            strategy: $strategy,
            paymentMethod: $paymentMethod,
        );
        $actualInputHash = $payload['input_hash'] ?? null;
        if (! is_string($actualInputHash) || ! hash_equals($expectedInputHash, $actualInputHash)) {
            $this->reject('Payment details changed. Review the payment again.', 'payment.review_mismatch');
        }

        $actualStateHash = $payload['state_hash'] ?? null;
        if (! is_string($actualStateHash) || ! hash_equals($this->stateHash($preview), $actualStateHash)) {
            $this->reject('Payment balances changed. Review the payment again.', 'payment.review_stale');
        }
    }

    /**
     * @return array<string, mixed>
     */
    private function decrypt(string $token): array
    {
        try {
            $payload = json_decode(Crypt::decryptString($token), true, 32, JSON_THROW_ON_ERROR);
        } catch (Throwable) {
            $this->reject('Invalid payment review. Review the payment again.', 'payment.review_invalid');
        }

        if (! is_array($payload)
            || ($payload['version'] ?? null) !== 1
            || ! is_int($payload['expires_at'] ?? null)) {
            $this->reject('Invalid payment review. Review the payment again.', 'payment.review_invalid');
        }

        return $payload;
    }

    /**
     * @param array<string, mixed>|null $target
     */
    private function inputHash(
        int $actorId,
        ScopeTypeEnum $scopeType,
        int $scopeId,
        PayModeEnum $mode,
        ?array $target,
        ?int $requestedAmountMinor,
        int $resolvedSourceAmountMinor,
        int $resolvedPayAmountMinor,
        string $payCurrencyCode,
        ?string $sourceCurrencyCode,
        ?string $fxRate,
        PayStrategyEnum $strategy,
        PaymentMethodEnum $paymentMethod,
    ): string {
        $normalizedTarget = null;
        if (is_array($target) && isset($target['source_type'], $target['source_id'])) {
            $normalizedTarget = [
                'source_type' => (int) $target['source_type'],
                'source_id' => (int) $target['source_id'],
            ];
        }

        return hash('sha256', $this->encode([
            'version' => 1,
            'actor_id' => $actorId,
            'scope_type' => $scopeType->value,
            'scope_id' => $scopeId,
            'mode' => $mode->value,
            'target' => $normalizedTarget,
            'requested_amount_minor' => $requestedAmountMinor,
            'resolved_source_amount_minor' => $resolvedSourceAmountMinor,
            'resolved_pay_amount_minor' => $resolvedPayAmountMinor,
            'pay_currency_code' => strtoupper(trim($payCurrencyCode)),
            'source_currency_code_filter' => is_string($sourceCurrencyCode) && trim($sourceCurrencyCode) !== ''
                ? strtoupper(trim($sourceCurrencyCode))
                : null,
            'fx_rate' => is_string($fxRate) && trim($fxRate) !== '' ? trim($fxRate) : null,
            'strategy' => $strategy->value,
            'payment_method' => $paymentMethod->value,
        ]));
    }

    /**
     * @param array<string, mixed> $preview
     */
    private function stateHash(array $preview): string
    {
        $allocations = array_map(
            static fn (array $row): array => [
                'obligation_id' => (int) ($row['obligation_id'] ?? 0),
                'source_type' => (int) ($row['source_type'] ?? 0),
                'source_id' => (int) ($row['source_id'] ?? 0),
                'creditor_id' => (int) ($row['creditor_id'] ?? 0),
                'currency_code' => strtoupper((string) ($row['currency_code'] ?? '')),
                'remaining_before' => (int) ($row['remaining_before'] ?? 0),
                'allocate_amount' => (int) ($row['allocate_amount'] ?? 0),
                'remaining_after' => (int) ($row['remaining_after'] ?? 0),
            ],
            is_array($preview['allocations'] ?? null) ? $preview['allocations'] : [],
        );

        return hash('sha256', $this->encode([
            'allocations' => $allocations,
            'total_allocated' => (int) ($preview['total_allocated'] ?? 0),
            'amount_left' => (int) ($preview['amount_left'] ?? 0),
        ]));
    }

    /**
     * @param array<string, mixed> $payload
     */
    private function encode(array $payload): string
    {
        return json_encode($payload, JSON_THROW_ON_ERROR | JSON_UNESCAPED_SLASHES);
    }

    private function ttlSeconds(): int
    {
        return max((int) config('payments.review_ttl_seconds', 300), 1);
    }

    private function reject(string $message, string $code): never
    {
        throw new DomainException(message: $message, status: 409, codeKey: $code);
    }
}
