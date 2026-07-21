<?php

declare(strict_types=1);

namespace App\Domain\Expenses\Actions\Pairs;

use App\Domain\Expenses\Models\Expense;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;
use Illuminate\Database\Eloquent\Collection;

final class ListPairExpensesAction
{
    /**
     * @return Collection<int, Expense>
     */
    public function execute(Pair $pair, int $actorId): Collection
    {
        if (! $pair->hasUser($actorId)) {
            throw new DomainException(
                message: 'You are not a member of this pair.',
                status: 403,
                codeKey: 'pair.not_member'
            );
        }

        return Expense::query()
            ->where('scope_type', ScopeTypeEnum::PAIR->value)
            ->where('scope_id', (int) $pair->id)
            ->latest('id')
            ->get();
    }
}
