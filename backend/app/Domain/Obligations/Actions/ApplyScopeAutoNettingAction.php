<?php

declare(strict_types=1);

namespace App\Domain\Obligations\Actions;

use App\Domain\Admin\Actions\FeatureFlagResolver;
use App\Domain\Shared\Enums\ScopeTypeEnum;

final readonly class ApplyScopeAutoNettingAction
{
    public function __construct(
        private NetPairSameCurrencyObligationsAction $netPairSameCurrencyObligations,
        private NetGroupSameCurrencyObligationsAction $netGroupSameCurrencyObligations,
        private FeatureFlagResolver $featureFlags,
    ) {}

    /**
     * @return array{
     *   scope_type:int,
     *   scope_id:int,
     *   applied:bool,
     *   netted_minor:int,
     *   currencies:array<string,int>
     * }
     */
    public function execute(ScopeTypeEnum $scopeType, int $scopeId): array
    {
        $scopeId = (int) $scopeId;
        if ($scopeId <= 0) {
            return [
                'scope_type' => $scopeType->value,
                'scope_id' => $scopeId,
                'applied' => false,
                'netted_minor' => 0,
                'currencies' => [],
            ];
        }

        if ($scopeType === ScopeTypeEnum::PAIR) {
            if (! $this->featureFlags->enabled(
                'obligations.netting.pair_same_currency_enabled',
                filter_var(config('obligations.netting.pair_same_currency_enabled', true), FILTER_VALIDATE_BOOL),
            )) {
                return [
                    'scope_type' => $scopeType->value,
                    'scope_id' => $scopeId,
                    'applied' => false,
                    'netted_minor' => 0,
                    'currencies' => [],
                ];
            }

            $result = $this->netPairSameCurrencyObligations->execute($scopeId);

            return [
                'scope_type' => $scopeType->value,
                'scope_id' => $scopeId,
                'applied' => true,
                'netted_minor' => (int) ($result['netted_minor'] ?? 0),
                'currencies' => (array) ($result['currencies'] ?? []),
            ];
        }

        if ($scopeType === ScopeTypeEnum::GROUP) {
            if (! $this->featureFlags->enabled(
                'obligations.netting.group_same_currency_enabled',
                filter_var(config('obligations.netting.group_same_currency_enabled', false), FILTER_VALIDATE_BOOL),
            )) {
                return [
                    'scope_type' => $scopeType->value,
                    'scope_id' => $scopeId,
                    'applied' => false,
                    'netted_minor' => 0,
                    'currencies' => [],
                ];
            }

            $result = $this->netGroupSameCurrencyObligations->execute($scopeId);

            return [
                'scope_type' => $scopeType->value,
                'scope_id' => $scopeId,
                'applied' => true,
                'netted_minor' => (int) ($result['netted_minor'] ?? 0),
                'currencies' => (array) ($result['currencies'] ?? []),
            ];
        }

        return [
            'scope_type' => $scopeType->value,
            'scope_id' => $scopeId,
            'applied' => false,
            'netted_minor' => 0,
            'currencies' => [],
        ];
    }
}
