<?php

declare(strict_types=1);

namespace App\Domain\Payments\Actions;

use App\Domain\Admin\Actions\FeatureFlagResolver;
use App\Domain\Shared\Exceptions\DomainException;

final readonly class EnsurePaymentFeatureEnabledAction
{
    public function __construct(
        private FeatureFlagResolver $featureFlags,
    ) {}

    public function ensureDirectPaymentsEnabled(): void
    {
        if (! $this->directPaymentsEnabled()) {
            throw new DomainException(
                message: 'Payments are currently disabled.',
                status: 503,
                codeKey: 'payments.direct.disabled'
            );
        }
    }

    public function directPaymentsEnabled(): bool
    {
        return $this->featureFlags->enabled(
            'payments.direct_cash_enabled',
            (bool) config('payments.features.direct_enabled', false),
        );
    }
}
