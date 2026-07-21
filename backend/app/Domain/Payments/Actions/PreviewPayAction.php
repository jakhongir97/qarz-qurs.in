<?php

declare(strict_types=1);

namespace App\Domain\Payments\Actions;

use App\Domain\Groups\Models\Group;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Payments\Actions\Core\PreparePayAmountAction;
use App\Domain\Payments\Actions\Core\PreviewPayCoreAction;
use App\Domain\Payments\Enums\PayModeEnum;
use App\Domain\Payments\Enums\PayStrategyEnum;
use App\Domain\Payments\Enums\PaymentMethodEnum;
use App\Domain\Payments\Support\PayReviewToken;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Support\CurrencyConverter;
use Illuminate\Support\Facades\Gate;

final readonly class PreviewPayAction
{
    public function __construct(
        private PreviewPayCoreAction $core,
        private PreparePayAmountAction $preparePayAmount,
        private CurrencyConverter $converter,
        private PayReviewToken $reviewToken,
    ) {
    }

    /**
     * @param int $actorId
     * @param array{
     *   scope_type: 'group'|'pair',
     *   scope_id: int,
     *   mode: 'all'|'target',
     *   amount?: int|null,
     *   pay_currency_code?: string|null,
     *   source_currency_code?: string|null,
     *   strategy?: int|string|null,
     *   target?: array|null
     * } $input
     *
     * @return mixed
     */
    public function execute(int $actorId, array $input)
    {
        [$scopeType, $scopeId] = $this->resolveScope(
            scopeType: (string) $input['scope_type'],
            scopeId: (int) $input['scope_id'],
            actorId: $actorId,
        );

        $mode = PayModeEnum::from((string) $input['mode']);

        $amount = array_key_exists('amount', $input)
            ? (int) $input['amount']
            : null;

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
        $strategy = isset($input['strategy'])
            ? (PayStrategyEnum::tryFrom((string) $input['strategy']) ?? PayStrategyEnum::OLDEST_FIRST)
            : PayStrategyEnum::OLDEST_FIRST;

        $result = $this->core->execute(
            scopeType: $scopeType,
            scopeId: $scopeId,
            payerId: $actorId,
            amount: $requestedSourceAmount,
            mode: $mode,
            target: $input['target'] ?? null,
            sourceCurrencyCode: isset($prepared['source_currency_code_filter'])
                ? (string) $prepared['source_currency_code_filter']
                : null,
            strategy: $strategy,
        );

        $effectiveSourceCurrency = $sourceCurrency ?? $payCurrency;
        $totalAllocatedSource = (int) ($result['total_allocated'] ?? 0);
        $amountLeftSource = (int) ($result['amount_left'] ?? 0);

        $result['requested_amount'] = $requestedSourceAmount;
        $result['requested_pay_amount'] = $requestedPayAmount;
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
        $result['source_currency_code_filter'] = $prepared['source_currency_code_filter'] ?? null;
        $result['pay_currency_code'] = $payCurrency->value;
        $result['fx_rate'] = $prepared['fx_rate'];

        $result += $this->reviewToken->issue(
            actorId: $actorId,
            scopeType: $scopeType,
            scopeId: $scopeId,
            mode: $mode,
            target: $input['target'] ?? null,
            requestedAmountMinor: $amount,
            resolvedSourceAmountMinor: $requestedSourceAmount,
            resolvedPayAmountMinor: $requestedPayAmount,
            payCurrencyCode: $payCurrency->value,
            sourceCurrencyCode: isset($prepared['source_currency_code_filter'])
                ? (string) $prepared['source_currency_code_filter']
                : null,
            fxRate: $prepared['fx_rate'],
            strategy: $strategy,
            paymentMethod: PaymentMethodEnum::CASH,
            preview: $result,
        );

        return $result;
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
