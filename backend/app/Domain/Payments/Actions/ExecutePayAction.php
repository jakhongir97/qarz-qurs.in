<?php

declare(strict_types=1);

namespace App\Domain\Payments\Actions;

use App\Domain\Groups\Models\Group;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Payments\Actions\Core\PreparePayAmountAction;
use App\Domain\Payments\Actions\Core\ExecutePayCoreAction;
use App\Domain\Payments\Enums\PayModeEnum;
use App\Domain\Payments\Enums\PaymentMethodEnum;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use Illuminate\Support\Facades\Gate;

final class ExecutePayAction
{
    public function __construct(
        private readonly ExecutePayCoreAction $core,
        private readonly EnsurePaymentFeatureEnabledAction $featureGate,
        private readonly PreparePayAmountAction $preparePayAmount,
    ) {
    }

    /**
     * @param int $actorId
     * @param array{
     *   scope_type: 'group'|'pair',
     *   scope_id: int,
     *   payment_method: 'cash',
     *   mode: 'all'|'target',
     *   amount?: int|null,
     *   pay_currency_code?: string|null,
     *   source_currency_code?: string|null,
     *   idempotency_key: string,
     *   review_token: string,
     *   target?: array|null
     * } $input
     *
     * @return mixed
     */
    public function execute(int $actorId, array $input)
    {
        $this->featureGate->ensureDirectPaymentsEnabled();

        [$scopeType, $scopeId] = $this->resolveScope(
            scopeType: (string) $input['scope_type'],
            scopeId: (int) $input['scope_id'],
            actorId: $actorId,
        );

        $mode = PayModeEnum::from((string) $input['mode']);
        $paymentMethod = PaymentMethodEnum::fromInput($input['payment_method'] ?? null);

        $amount = array_key_exists('amount', $input)
            ? (int) $input['amount']
            : null;

        $replay = $this->core->replayIfExists(
            scopeType: $scopeType,
            scopeId: $scopeId,
            payerId: $actorId,
            mode: $mode,
            target: $input['target'] ?? null,
            idempotencyKey: $input['idempotency_key'] ?? null,
            requestAmountMinor: $amount,
            requestedPayCurrencyCode: isset($input['pay_currency_code'])
                ? (string) $input['pay_currency_code']
                : null,
            sourceCurrencyCode: isset($input['source_currency_code'])
                ? (string) $input['source_currency_code']
                : null,
            paymentMethod: $paymentMethod,
        );

        if (is_array($replay)) {
            return $replay;
        }

        $prepared = $this->preparePayAmount->execute(
            scopeType: $scopeType,
            scopeId: $scopeId,
            payerId: $actorId,
            mode: $mode,
            target: $input['target'] ?? null,
            requestedPayAmountMinor: $amount,
            requestedPayCurrencyCode: isset($input['pay_currency_code'])
                ? (string) $input['pay_currency_code']
                : null,
            requestedSourceCurrencyCode: isset($input['source_currency_code'])
                ? (string) $input['source_currency_code']
                : null,
        );

        $sourceCurrency = $prepared['source_currency'];
        $payCurrency = $prepared['pay_currency'];
        $requestedSourceAmount = (int) $prepared['source_amount_minor'];
        $requestedPayAmount = (int) $prepared['pay_amount_minor'];

        return $this->core->execute(
            scopeType: $scopeType,
            scopeId: $scopeId,
            payerId: $actorId,
            amount: $requestedSourceAmount,
            mode: $mode,
            target: $input['target'] ?? null,
            idempotencyKey: $input['idempotency_key'] ?? null,
            requestAmountMinor: $amount,
            preparedPayAmountMinor: $requestedPayAmount,
            payCurrency: $payCurrency,
            sourceCurrency: $sourceCurrency,
            sourceCurrencyCode: isset($prepared['source_currency_code_filter'])
                ? (string) $prepared['source_currency_code_filter']
                : null,
            fxRate: $prepared['fx_rate'],
            paymentMethod: $paymentMethod,
            reviewToken: isset($input['review_token']) ? (string) $input['review_token'] : null,
        );
    }

    /**
     * @return array{0: ScopeTypeEnum, 1: int}
     */
    private function resolveScope(string $scopeType, int $scopeId, int $actorId): array
    {
        if ($scopeType === 'group') {
            $group = Group::query()->findOrFail($scopeId);
            Gate::authorize('view', $group);

            return [ScopeTypeEnum::GROUP, (int) $group->id];
        }

        $pair = Pair::query()->findOrFail($scopeId);

        if (! $pair->hasUser($actorId)) {
            abort(403, 'You are not allowed to access this pair.');
        }

        return [ScopeTypeEnum::PAIR, (int) $pair->id];
    }
}
