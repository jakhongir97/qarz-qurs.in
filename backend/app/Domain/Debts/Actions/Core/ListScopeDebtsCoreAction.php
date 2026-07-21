<?php

declare(strict_types=1);

namespace App\Domain\Debts\Actions\Core;

use App\Domain\Debts\Models\Debt;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use Illuminate\Database\Eloquent\Collection;

final class ListScopeDebtsCoreAction
{
    /**
     * @return Collection<int, Debt>
     */
    public function execute(ScopeTypeEnum $scopeType, int $scopeId): Collection
    {
        return Debt::query()
            ->where('scope_type', $scopeType->value)
            ->where('scope_id', $scopeId)
            ->latest('id')
            ->get();
    }
}
