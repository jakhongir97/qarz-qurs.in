<?php

declare(strict_types=1);

namespace App\Domain\Payments\Actions\Core;

use App\Domain\Payments\Enums\CashPaymentRequestStatusEnum;
use App\Domain\Payments\Enums\PaymentMethodEnum;
use App\Domain\Payments\Enums\PayModeEnum;
use App\Domain\Payments\Enums\PayStrategyEnum;
use App\Domain\Payments\Models\CashPaymentRequest;
use App\Domain\Payments\Models\CashPaymentRequestAllocation;
use App\Domain\Payments\Models\PaymentIdempotency;
use App\Domain\Payments\Support\CashPaymentRequestFormatter;
use App\Domain\Payments\Support\PayReviewToken;
use App\Domain\Shared\Actions\BroadcastScopeUpdateAction;
use App\Domain\Shared\Enums\CurrencyCodeEnum;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;
use App\Domain\Shared\Support\CurrencyConverter;
use Brick\Math\BigInteger;
use Illuminate\Database\Eloquent\Collection;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Throwable;

final readonly class ExecutePayCoreAction
{
    public function __construct(
        private PreviewPayCoreAction $preview,
        private BroadcastScopeUpdateAction $broadcastScopeUpdate,
        private CurrencyConverter $converter,
        private PayReviewToken $reviewToken,
    ) {}

    public function totalDue(
        ScopeTypeEnum $scopeType,
        int $scopeId,
        int $payerId,
        PayModeEnum $mode,
        ?array $target,
        ?string $sourceCurrencyCode = null,
    ): int {
        return $this->preview->totalDue(
            scopeType: $scopeType,
            scopeId: $scopeId,
            payerId: $payerId,
            mode: $mode,
            target: $target,
            sourceCurrencyCode: $sourceCurrencyCode,
        );
    }

    /**
     * @return array<string,mixed>
     *
     * @throws Throwable
     */
    public function execute(
        ScopeTypeEnum $scopeType,
        int $scopeId,
        int $payerId,
        int $amount,
        PayModeEnum $mode,
        ?array $target,
        ?string $idempotencyKey,
        ?int $requestAmountMinor,
        int $preparedPayAmountMinor,
        CurrencyCodeEnum $payCurrency,
        ?CurrencyCodeEnum $sourceCurrency,
        ?string $sourceCurrencyCode = null,
        ?string $fxRate = null,
        PayStrategyEnum $strategy = PayStrategyEnum::OLDEST_FIRST,
        PaymentMethodEnum $paymentMethod = PaymentMethodEnum::CASH,
        ?string $reviewToken = null,
    ): array {
        return DB::transaction(function () use (
            $scopeType,
            $scopeId,
            $payerId,
            $amount,
            $mode,
            $target,
            $idempotencyKey,
            $requestAmountMinor,
            $preparedPayAmountMinor,
            $payCurrency,
            $sourceCurrency,
            $sourceCurrencyCode,
            $fxRate,
            $strategy,
            $paymentMethod,
            $reviewToken,
        ) {
            $idempotencyKey = $this->normalizeRequiredIdempotencyKey($idempotencyKey);
            $baseRequestPayload = $this->baseRequestPayload(
                scopeType: $scopeType,
                scopeId: $scopeId,
                payerId: $payerId,
                mode: $mode,
                target: $target,
                requestAmountMinor: $requestAmountMinor,
                payCurrencyCode: $payCurrency->value,
                sourceCurrencyCode: $sourceCurrencyCode,
                strategy: $strategy,
                paymentMethod: $paymentMethod,
            );

            $claimed = PaymentIdempotency::query()->insertOrIgnore([
                'payer_id' => $payerId,
                'idempotency_key' => $idempotencyKey,
                'scope_type' => $scopeType->value,
                'scope_id' => $scopeId,
                'request_fingerprint' => $this->fingerprint($baseRequestPayload),
                'request_payload' => $this->encodePayload($baseRequestPayload),
                'response_payload' => null,
                'created_at' => now(),
                'updated_at' => now(),
            ]);

            /** @var PaymentIdempotency $idempotency */
            $idempotency = PaymentIdempotency::query()
                ->where('payer_id', $payerId)
                ->where('idempotency_key', $idempotencyKey)
                ->lockForUpdate()
                ->firstOrFail();

            if ($claimed === 0) {
                return $this->replayOrReject($idempotency, $baseRequestPayload);
            }

            $preview = $this->preview->execute(
                scopeType: $scopeType,
                scopeId: $scopeId,
                payerId: $payerId,
                amount: $amount,
                mode: $mode,
                target: $target,
                sourceCurrencyCode: $sourceCurrencyCode,
                strategy: $strategy,
                lockForReservation: true,
            );

            $this->reviewToken->assertCurrent(
                token: (string) $reviewToken,
                actorId: $payerId,
                scopeType: $scopeType,
                scopeId: $scopeId,
                mode: $mode,
                target: $target,
                requestedAmountMinor: $requestAmountMinor,
                resolvedSourceAmountMinor: $amount,
                resolvedPayAmountMinor: $preparedPayAmountMinor,
                payCurrencyCode: $payCurrency->value,
                sourceCurrencyCode: $sourceCurrencyCode,
                fxRate: $fxRate,
                strategy: $strategy,
                paymentMethod: $paymentMethod,
                preview: $preview,
            );

            if (($preview['total_allocated'] ?? 0) <= 0) {
                throw new DomainException(
                    message: 'No open obligations to pay.',
                    status: 409,
                    codeKey: 'payment.no_open_obligations'
                );
            }

            $requests = new Collection;
            $allocationsByReceiver = collect($preview['allocations'] ?? [])
                ->groupBy(static fn (array $row): int => (int) $row['creditor_id']);
            $totalAllocatedSource = (int) ($preview['total_allocated'] ?? 0);
            $totalAllocatedTender = $this->proportionalMinor(
                part: $totalAllocatedSource,
                total: $amount,
                convertedTotal: $preparedPayAmountMinor,
            );
            $tenderAmountLeft = $totalAllocatedTender;
            $receiverIndex = 0;
            $receiverCount = $allocationsByReceiver->count();
            $requestedAt = now();
            $expiresAt = $requestedAt->copy()->addMinutes($this->cashRequestExpiryMinutes());

            foreach ($allocationsByReceiver as $receiverId => $rows) {
                $sourceAmount = (int) $rows->sum(static fn (array $row): int => (int) $row['allocate_amount']);
                $receiverIndex++;
                $tenderAmount = $receiverIndex === $receiverCount
                    ? $tenderAmountLeft
                    : min(
                        $tenderAmountLeft,
                        $this->proportionalMinor(
                            part: $sourceAmount,
                            total: $totalAllocatedSource,
                            convertedTotal: $totalAllocatedTender,
                        ),
                    );
                $tenderAmountLeft -= $tenderAmount;

                $request = CashPaymentRequest::create([
                    'scope_type' => $scopeType,
                    'scope_id' => $scopeId,
                    'payer_id' => $payerId,
                    'receiver_id' => (int) $receiverId,
                    'amount' => $sourceAmount,
                    'currency_code' => (string) ($rows->first()['currency_code'] ?? 'UZS'),
                    'tender_amount' => $tenderAmount,
                    'tender_currency_code' => $payCurrency->value,
                    'reviewed_fx_rate' => $fxRate,
                    'status' => CashPaymentRequestStatusEnum::PENDING,
                    'idempotency_key' => $idempotencyKey,
                    'requested_at' => $requestedAt,
                    'expires_at' => $expiresAt,
                ]);

                foreach ($rows as $row) {
                    CashPaymentRequestAllocation::create([
                        'cash_payment_request_id' => (int) $request->id,
                        'obligation_id' => (int) $row['obligation_id'],
                        'amount' => (int) $row['allocate_amount'],
                    ]);
                }

                $requests->push($request->refresh()->load(['allocations.obligation']));
            }

            $this->broadcastScopeUpdate->execute(
                scopeType: $scopeType,
                scopeId: $scopeId,
                actorId: $payerId,
                type: 'cash_payment.requested',
                entityType: 'cash_payment_request',
                entityId: null,
                payload: [
                    'mode' => $mode->value,
                    'payment_method' => $paymentMethod->value,
                    'requested_amount' => (int) $amount,
                    'total_allocated' => (int) ($preview['total_allocated'] ?? 0),
                    'amount_left' => (int) ($preview['amount_left'] ?? 0),
                    'allocations_count' => count($preview['allocations'] ?? []),
                    'source_currency_code' => $sourceCurrencyCode,
                    'sources' => collect($preview['allocations'] ?? [])
                        ->map(static fn (array $row): array => [
                            'source_type' => (int) $row['source_type'],
                            'source_id' => (int) $row['source_id'],
                        ])
                        ->unique(static fn (array $row): string => $row['source_type'].':'.$row['source_id'])
                        ->values()
                        ->all(),
                ],
            );

            $result = $this->formatCashRequestsResult(
                requests: $requests,
                requestedAmountMinor: $amount,
                paymentMethod: $paymentMethod,
                previewAllocations: $preview['allocations'] ?? [],
            );

            $result = $this->addCurrencyMetadata(
                result: $result,
                requestedSourceAmountMinor: $amount,
                requestedPayAmountMinor: $preparedPayAmountMinor,
                sourceCurrency: $sourceCurrency,
                payCurrency: $payCurrency,
                sourceCurrencyCodeFilter: $sourceCurrencyCode,
                fxRate: $fxRate,
            );

            $requestPayload = $this->completeRequestPayload(
                basePayload: $baseRequestPayload,
                previewAllocations: $preview['allocations'] ?? [],
                resolvedSourceAmountMinor: $amount,
                resolvedPayAmountMinor: $preparedPayAmountMinor,
                fallbackSettlementCurrency: ($sourceCurrency ?? $payCurrency)->value,
            );

            $idempotency->request_fingerprint = $this->fingerprint($requestPayload);
            $idempotency->request_payload = $requestPayload;
            $idempotency->response_payload = $result;
            $idempotency->save();

            return $result;
        }, 3);
    }

    /**
     * Returns a completed response before mutable obligation state is inspected.
     *
     * @return array<string, mixed>|null
     */
    public function replayIfExists(
        ScopeTypeEnum $scopeType,
        int $scopeId,
        int $payerId,
        PayModeEnum $mode,
        ?array $target,
        ?string $idempotencyKey,
        ?int $requestAmountMinor,
        ?string $requestedPayCurrencyCode,
        ?string $sourceCurrencyCode,
        PayStrategyEnum $strategy = PayStrategyEnum::OLDEST_FIRST,
        PaymentMethodEnum $paymentMethod = PaymentMethodEnum::CASH,
    ): ?array {
        $idempotencyKey = $this->normalizeRequiredIdempotencyKey($idempotencyKey);

        /** @var PaymentIdempotency|null $idempotency */
        $idempotency = PaymentIdempotency::query()
            ->where('payer_id', $payerId)
            ->where('idempotency_key', $idempotencyKey)
            ->first();

        if (! $idempotency instanceof PaymentIdempotency) {
            if (CashPaymentRequest::query()
                ->where('payer_id', $payerId)
                ->where('idempotency_key', $idempotencyKey)
                ->exists()) {
                throw new DomainException(
                    message: 'This key belongs to a legacy payment without a response snapshot. Retry with a new UUID.',
                    status: 409,
                    codeKey: 'payment.idempotency_legacy_conflict'
                );
            }

            return null;
        }

        $baseRequestPayload = $this->baseRequestPayload(
            scopeType: $scopeType,
            scopeId: $scopeId,
            payerId: $payerId,
            mode: $mode,
            target: $target,
            requestAmountMinor: $requestAmountMinor,
            payCurrencyCode: $this->normalizePayCurrencyCode($requestedPayCurrencyCode),
            sourceCurrencyCode: $sourceCurrencyCode,
            strategy: $strategy,
            paymentMethod: $paymentMethod,
        );

        return $this->replayOrReject($idempotency, $baseRequestPayload);
    }

    private function proportionalMinor(int $part, int $total, int $convertedTotal): int
    {
        if ($part <= 0 || $total <= 0 || $convertedTotal <= 0) {
            return 0;
        }

        return BigInteger::of($part)
            ->multipliedBy($convertedTotal)
            ->plus(intdiv($total, 2))
            ->quotient($total)
            ->toInt();
    }

    private function normalizeRequiredIdempotencyKey(?string $idempotencyKey): string
    {
        $normalized = strtolower(trim((string) $idempotencyKey));

        if ($normalized === '') {
            throw new DomainException(
                message: 'A UUID idempotency key is required.',
                status: 422,
                codeKey: 'payment.idempotency_key_required'
            );
        }

        if (! Str::isUuid($normalized)) {
            throw new DomainException(
                message: 'The idempotency key must be a UUID.',
                status: 422,
                codeKey: 'payment.idempotency_key_invalid'
            );
        }

        return $normalized;
    }

    private function normalizePayCurrencyCode(?string $requestedCode): string
    {
        $code = strtoupper(trim((string) (
            $requestedCode !== null && trim($requestedCode) !== ''
                ? $requestedCode
                : config('currency.default_code', 'UZS')
        )));

        if (! CurrencyCodeEnum::tryFrom($code) instanceof CurrencyCodeEnum) {
            throw new DomainException(
                message: 'Unsupported pay currency.',
                status: 422,
                codeKey: 'payment.currency_not_supported'
            );
        }

        return $code;
    }

    /**
     * @return array<string, mixed>
     */
    private function baseRequestPayload(
        ScopeTypeEnum $scopeType,
        int $scopeId,
        int $payerId,
        PayModeEnum $mode,
        ?array $target,
        ?int $requestAmountMinor,
        string $payCurrencyCode,
        ?string $sourceCurrencyCode,
        PayStrategyEnum $strategy,
        PaymentMethodEnum $paymentMethod,
    ): array {
        $sourceCurrencyCode = is_string($sourceCurrencyCode) && trim($sourceCurrencyCode) !== ''
            ? strtoupper(trim($sourceCurrencyCode))
            : null;

        if ($sourceCurrencyCode !== null && ! CurrencyCodeEnum::tryFrom($sourceCurrencyCode) instanceof CurrencyCodeEnum) {
            throw new DomainException(
                message: 'Unsupported source currency filter.',
                status: 422,
                codeKey: 'payment.currency_not_supported'
            );
        }

        $normalizedTarget = null;
        if (is_array($target) && isset($target['source_type'], $target['source_id'])) {
            $normalizedTarget = [
                'source_type' => (int) $target['source_type'],
                'source_id' => (int) $target['source_id'],
            ];
        }

        return [
            'version' => 1,
            'scope_type' => $scopeType->value,
            'scope_id' => $scopeId,
            'payer_id' => $payerId,
            'receiver_ids' => [],
            'requested_amount_minor' => $requestAmountMinor,
            'resolved_source_amount_minor' => null,
            'resolved_pay_amount_minor' => null,
            'pay_currency_code' => $this->normalizePayCurrencyCode($payCurrencyCode),
            'source_currency_code_filter' => $sourceCurrencyCode,
            'settlement_currency_code' => null,
            'mode' => $mode->value,
            'payment_method' => $paymentMethod->value,
            'strategy' => $strategy->value,
            'target' => $normalizedTarget,
        ];
    }

    /**
     * @param array<string, mixed> $basePayload
     * @param array<int, array<string, mixed>> $previewAllocations
     * @return array<string, mixed>
     */
    private function completeRequestPayload(
        array $basePayload,
        array $previewAllocations,
        int $resolvedSourceAmountMinor,
        int $resolvedPayAmountMinor,
        string $fallbackSettlementCurrency,
    ): array {
        $receiverIds = collect($previewAllocations)
            ->map(static fn (array $row): int => (int) $row['creditor_id'])
            ->unique()
            ->sort()
            ->values()
            ->all();
        $settlementCurrencies = collect($previewAllocations)
            ->map(static fn (array $row): string => strtoupper((string) $row['currency_code']))
            ->unique()
            ->sort()
            ->values();

        if ($settlementCurrencies->count() > 1) {
            throw new DomainException(
                message: 'Selected obligations contain different currencies. Specify source_currency_code.',
                status: 409,
                codeKey: 'payment.multi_currency_not_supported'
            );
        }

        $basePayload['receiver_ids'] = $receiverIds;
        $basePayload['resolved_source_amount_minor'] = $resolvedSourceAmountMinor;
        $basePayload['resolved_pay_amount_minor'] = $resolvedPayAmountMinor;
        $basePayload['settlement_currency_code'] = (string) ($settlementCurrencies->first()
            ?? strtoupper($fallbackSettlementCurrency));

        return $basePayload;
    }

    /**
     * @param array<string, mixed> $baseRequestPayload
     * @return array<string, mixed>
     */
    private function replayOrReject(
        PaymentIdempotency $idempotency,
        array $baseRequestPayload,
    ): array {
        $storedRequest = $idempotency->request_payload;
        $storedResponse = $idempotency->response_payload;
        $derivedKeys = [
            'receiver_ids',
            'resolved_source_amount_minor',
            'resolved_pay_amount_minor',
            'settlement_currency_code',
        ];

        if (! is_array($storedRequest) || ! is_array($storedResponse)) {
            throw new DomainException(
                message: 'The original payment attempt did not complete. Retry with a new UUID.',
                status: 409,
                codeKey: 'payment.idempotency_incomplete'
            );
        }

        foreach ($derivedKeys as $key) {
            if (! array_key_exists($key, $storedRequest)) {
                throw new DomainException(
                    message: 'The stored idempotency request is incomplete. Retry with a new UUID.',
                    status: 409,
                    codeKey: 'payment.idempotency_incomplete'
                );
            }

            $baseRequestPayload[$key] = $storedRequest[$key];
        }

        if (! hash_equals($idempotency->request_fingerprint, $this->fingerprint($baseRequestPayload))) {
            throw new DomainException(
                message: 'This idempotency key was already used with a different payment request.',
                status: 409,
                codeKey: 'payment.idempotency_conflict'
            );
        }

        $storedResponse['idempotent_replay'] = true;

        return $storedResponse;
    }

    /**
     * @param array<string, mixed> $payload
     */
    private function fingerprint(array $payload): string
    {
        return hash('sha256', $this->encodePayload($payload));
    }

    /**
     * @param array<string, mixed> $payload
     */
    private function encodePayload(array $payload): string
    {
        return json_encode($payload, JSON_THROW_ON_ERROR | JSON_UNESCAPED_SLASHES);
    }

    /**
     * @param array<string, mixed> $result
     * @return array<string, mixed>
     */
    private function addCurrencyMetadata(
        array $result,
        int $requestedSourceAmountMinor,
        int $requestedPayAmountMinor,
        ?CurrencyCodeEnum $sourceCurrency,
        CurrencyCodeEnum $payCurrency,
        ?string $sourceCurrencyCodeFilter,
        ?string $fxRate,
    ): array {
        $effectiveSourceCurrency = $sourceCurrency ?? $payCurrency;
        $totalAllocatedSource = (int) ($result['total_allocated'] ?? 0);
        $amountLeftSource = (int) ($result['amount_left'] ?? 0);

        $result['requested_amount'] = $requestedSourceAmountMinor;
        $result['requested_pay_amount'] = $requestedPayAmountMinor;
        $result['total_allocated_pay_amount'] = $this->converter->convertMinor(
            $totalAllocatedSource,
            $effectiveSourceCurrency,
            $payCurrency
        );
        $result['amount_left_pay_amount'] = $this->converter->convertMinor(
            $amountLeftSource,
            $effectiveSourceCurrency,
            $payCurrency
        );
        $result['source_currency_code'] = $effectiveSourceCurrency->value;
        $result['source_currency_code_filter'] = $sourceCurrencyCodeFilter;
        $result['pay_currency_code'] = $payCurrency->value;
        $result['fx_rate'] = $fxRate;

        return $result;
    }

    private function cashRequestExpiryMinutes(): int
    {
        return max((int) config('payments.cash_requests.expires_minutes', 1440), 1);
    }

    private function formatCashRequestsResult(
        Collection $requests,
        int $requestedAmountMinor,
        PaymentMethodEnum $paymentMethod,
        array $previewAllocations,
    ): array {
        $requests->loadMissing(['allocations.obligation']);

        $totalAllocated = (int) $requests->sum(static fn (CashPaymentRequest $request): int => (int) $request->amount);
        $sourceCurrencyCodes = [];

        foreach ($requests as $request) {
            $sourceCurrencyCodes[$request->currency_code->value] = true;
        }

        $status = $this->cashRequestsTopLevelStatus($requests);

        $result = [
            'success' => true,
            'status' => $status,
            'message' => $this->cashRequestsMessage($status, $paymentMethod),
            'requested_amount' => $requestedAmountMinor,
            'total_allocated' => $totalAllocated,
            'amount_left' => max($requestedAmountMinor - $totalAllocated, 0),
            'source_currency_code' => count($sourceCurrencyCodes) === 1
                ? (string) array_key_first($sourceCurrencyCodes)
                : null,
            'allocations' => $previewAllocations,
            'executed' => [],
            'cash_payment_requests' => $requests
                ->map(static fn (CashPaymentRequest $request): array => CashPaymentRequestFormatter::format($request))
                ->values()
                ->all(),
        ] + $this->cashRequestsSettlementMetadata($status, $paymentMethod);

        return $result;
    }

    private function cashRequestsTopLevelStatus(Collection $requests): string
    {
        $statuses = $requests
            ->map(static fn (CashPaymentRequest $request): int => $request->status->value)
            ->unique()
            ->values();

        if ($statuses->count() === 1) {
            return match ($statuses->first()) {
                CashPaymentRequestStatusEnum::PENDING->value => 'pending_receiver_confirmation',
                CashPaymentRequestStatusEnum::CONFIRMED->value => 'confirmed',
                CashPaymentRequestStatusEnum::CANCELLED->value => 'cancelled',
                CashPaymentRequestStatusEnum::DISPUTED->value => 'disputed',
                CashPaymentRequestStatusEnum::EXPIRED->value => 'expired',
                default => 'unknown',
            };
        }

        return 'mixed';
    }

    private function cashRequestsMessage(string $status, PaymentMethodEnum $paymentMethod): string
    {
        return match ($status) {
            'confirmed' => 'Cash payment was already confirmed by the receiver. No bank transfer was initiated by Qarz-Qurs.',
            'cancelled' => 'Cash payment request was cancelled before ledger settlement.',
            'disputed' => 'Cash payment request was disputed before ledger settlement.',
            'expired' => 'Cash payment request expired before ledger settlement.',
            'mixed' => 'Cash payment requests have mixed receiver-confirmation statuses.',
            default => $paymentMethod->executionMessage(),
        };
    }

    /**
     * @return array<string, mixed>
     */
    private function cashRequestsSettlementMetadata(string $status, PaymentMethodEnum $paymentMethod): array
    {
        if ($status === 'confirmed') {
            return [
                'payment_method' => $paymentMethod->value,
                'settlement_type' => 'manual_cash',
                'ledger_status' => 'recorded',
                'money_movement_status' => 'not_initiated_by_qarz_qurs',
                'qarz_qurs_initiated_money_movement' => false,
            ];
        }

        if (in_array($status, ['cancelled', 'disputed', 'expired'], true)) {
            return [
                'payment_method' => $paymentMethod->value,
                'settlement_type' => 'manual_cash',
                'ledger_status' => 'not_recorded',
                'money_movement_status' => 'not_initiated_by_qarz_qurs',
                'qarz_qurs_initiated_money_movement' => false,
            ];
        }

        return $paymentMethod->settlementMetadata();
    }
}
