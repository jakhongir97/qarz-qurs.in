<?php

declare(strict_types=1);

namespace App\Domain\Payments\Actions\Groups;

use App\Domain\Groups\Models\Group;
use App\Domain\Payments\Actions\EnsurePaymentFeatureEnabledAction;
use App\Domain\Payments\Actions\Core\PreparePayAmountAction;
use App\Domain\Payments\Actions\Core\PreviewPayCoreAction;
use App\Domain\Payments\Enums\PayModeEnum;
use App\Domain\Payments\Enums\PayStrategyEnum;
use App\Domain\Payments\Enums\PaymentMethodEnum;
use App\Domain\Payments\Support\PayReviewToken;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;
use App\Domain\Shared\Support\CurrencyConverter;

final readonly class PreviewGroupPayAction
{
    public function __construct(
        private PreviewPayCoreAction $core,
        private EnsurePaymentFeatureEnabledAction $featureGate,
        private PreparePayAmountAction $preparePayAmount,
        private CurrencyConverter $converter,
        private PayReviewToken $reviewToken,
    ) {}

    public function execute(Group $group, int $actorId, array $input): array
    {
        $this->featureGate->ensureDirectPaymentsEnabled();

        if (! $group->hasUser($actorId)) {
            throw new DomainException('Not a group member', 403);
        }

        $mode = PayModeEnum::from($input['mode']);

        $prepared = $this->preparePayAmount->execute(
            scopeType: ScopeTypeEnum::GROUP,
            scopeId: (int) $group->id,
            payerId: (int) $actorId,
            mode: $mode,
            target: $input['target'] ?? null,
            requestedPayAmountMinor: isset($input['amount']) ? (int) $input['amount'] : null,
            requestedPayCurrencyCode: isset($input['pay_currency_code']) ? (string) $input['pay_currency_code'] : null,
            requestedSourceCurrencyCode: isset($input['source_currency_code']) ? (string) $input['source_currency_code'] : null,
        );

        $sourceCurrency = $prepared['source_currency'];
        $payCurrency = $prepared['pay_currency'];
        $requestedSourceAmount = (int) $prepared['source_amount_minor'];
        $requestedPayAmount = (int) $prepared['pay_amount_minor'];
        $strategy = isset($input['strategy'])
            ? (PayStrategyEnum::tryFrom((string) $input['strategy']) ?? PayStrategyEnum::OLDEST_FIRST)
            : PayStrategyEnum::OLDEST_FIRST;

        $result = $this->core->execute(
            scopeType: ScopeTypeEnum::GROUP,
            scopeId: (int) $group->id,
            payerId: (int) $actorId,
            amount: $requestedSourceAmount,
            mode: $mode,
            target: $input['target'] ?? null,
            sourceCurrencyCode: isset($prepared['source_currency_code_filter'])
                ? (string) $prepared['source_currency_code_filter']
                : null,
            strategy: $strategy,
        );

        if (($result['total_allocated'] ?? 0) === 0) {
            throw new DomainException(
                message: 'Nothing to pay.',
                status: 422,
                codeKey: 'payment.nothing_to_pay'
            );
        }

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
            scopeType: ScopeTypeEnum::GROUP,
            scopeId: (int) $group->id,
            mode: $mode,
            target: $input['target'] ?? null,
            requestedAmountMinor: isset($input['amount']) ? (int) $input['amount'] : null,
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
}
