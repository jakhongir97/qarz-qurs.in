<?php

declare(strict_types=1);

namespace App\Domain\ObligationConsolidations\Actions;

use App\Domain\Admin\Actions\FeatureFlagResolver;
use App\Domain\Shared\Exceptions\DomainException;

final readonly class EnsureObligationConsolidationEnabledAction
{
    public function __construct(
        private FeatureFlagResolver $featureFlags,
    ) {}

    public function execute(): void
    {
        if ($this->enabled()) {
            return;
        }

        throw new DomainException(
            message: 'Obligation consolidation is not available.',
            status: 404,
            codeKey: 'obligation_consolidation.disabled'
        );
    }

    public function enabled(): bool
    {
        return $this->featureFlags->enabled(
            'obligations.consolidation.enabled',
            filter_var(config('obligations.consolidation.enabled', false), FILTER_VALIDATE_BOOL),
        );
    }
}
