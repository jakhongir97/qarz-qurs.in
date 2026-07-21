<?php

declare(strict_types=1);

namespace App\Domain\Payments\Actions\Groups;

use App\Domain\Groups\Models\Group;
use App\Domain\Payments\Actions\EnsurePaymentFeatureEnabledAction;
use App\Domain\Payments\Actions\Core\PreparePayAmountAction;
use App\Domain\Payments\Actions\Core\ExecutePayCoreAction;
use App\Domain\Payments\Enums\PayModeEnum;
use App\Domain\Payments\Enums\PaymentMethodEnum;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;

final readonly class ExecuteGroupPayAction
{
    public function __construct(
        private ExecutePayCoreAction $core,
        private EnsurePaymentFeatureEnabledAction $featureGate,
        private PreparePayAmountAction $preparePayAmount,
    ) {}

    public function execute(Group $group, int $actorId, array $input): array
    {
        $this->featureGate->ensureDirectPaymentsEnabled();

        if (! $group->hasUser($actorId)) {
            throw new DomainException('Not a group member', 403);
        }

        $mode = PayModeEnum::from($input['mode']);
        $paymentMethod = PaymentMethodEnum::fromInput($input['payment_method'] ?? null);
        $requestAmountMinor = isset($input['amount']) ? (int) $input['amount'] : null;

        $replay = $this->core->replayIfExists(
            scopeType: ScopeTypeEnum::GROUP,
            scopeId: (int) $group->id,
            payerId: $actorId,
            mode: $mode,
            target: $input['target'] ?? null,
            idempotencyKey: $input['idempotency_key'] ?? null,
            requestAmountMinor: $requestAmountMinor,
            requestedPayCurrencyCode: isset($input['pay_currency_code']) ? (string) $input['pay_currency_code'] : null,
            sourceCurrencyCode: isset($input['source_currency_code']) ? (string) $input['source_currency_code'] : null,
            paymentMethod: $paymentMethod,
        );

        if (is_array($replay)) {
            return $replay;
        }

        $prepared = $this->preparePayAmount->execute(
            scopeType: ScopeTypeEnum::GROUP,
            scopeId: (int) $group->id,
            payerId: (int) $actorId,
            mode: $mode,
            target: $input['target'] ?? null,
            requestedPayAmountMinor: $requestAmountMinor,
            requestedPayCurrencyCode: isset($input['pay_currency_code']) ? (string) $input['pay_currency_code'] : null,
            requestedSourceCurrencyCode: isset($input['source_currency_code']) ? (string) $input['source_currency_code'] : null,
        );

        $sourceCurrency = $prepared['source_currency'];
        $payCurrency = $prepared['pay_currency'];
        $requestedSourceAmount = (int) $prepared['source_amount_minor'];
        $requestedPayAmount = (int) $prepared['pay_amount_minor'];

        return $this->core->execute(
            scopeType: ScopeTypeEnum::GROUP,
            scopeId: $group->id,
            payerId: $actorId,
            amount: $requestedSourceAmount,
            mode: $mode,
            target: $input['target'] ?? null,
            idempotencyKey: $input['idempotency_key'] ?? null,
            requestAmountMinor: $requestAmountMinor,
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
}
