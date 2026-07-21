<?php

declare(strict_types=1);

namespace App\Domain\Debts\Actions\Pairs;

use App\Domain\Debts\Actions\Core\ListScopeDebtsCoreAction;
use App\Domain\Debts\Models\Debt;
use App\Domain\Obligations\Support\OverdueBucket;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;
use Illuminate\Support\Collection;

final readonly class ListPairDebtsAction
{
    public function __construct(
        private ListScopeDebtsCoreAction $core,
    ) {}

    public function execute(Pair $pair, int $actorId): Collection
    {
        if (! $pair->hasUser($actorId)) {
            throw new DomainException(
                message: 'You are not a member of this pair.',
                status: 403,
                codeKey: 'pair.not_member'
            );
        }

        $debts = $this->core->execute(
            scopeType: ScopeTypeEnum::PAIR,
            scopeId: (int) $pair->id,
        );

        return $debts->map(static function (Debt $debt): array {
            return [
                'id' => (int) $debt->id,
                'scope_type' => (int) $debt->scope_type->value,
                'scope_id' => (int) $debt->scope_id,

                'creator_id' => (int) $debt->creator_id,
                'borrower_id' => (int) $debt->borrower_id,

                'mode' => (int) $debt->mode->value,
                'currency_code' => (string) $debt->currency_code->value,
                'title' => (string) $debt->title,
                'note' => $debt->note,
                'period' => $debt->period,
                'due_date' => $debt->due_date?->toDateString(),
                'legalization_requested' => (bool) $debt->legalization_requested,
                'overdue' => OverdueBucket::fromDueDate($debt->due_date, $debt->settled_at !== null),

                'status' => (int) $debt->status->value,

                'finalized_amount' => $debt->finalized_amount !== null
                    ? (string) $debt->finalized_amount
                    : null,

                'finalized_at' => $debt->finalized_at?->toIso8601String(),
                'settled_at' => $debt->settled_at?->toIso8601String(),

                'created_at' => $debt->created_at?->toIso8601String(),
                'updated_at' => $debt->updated_at?->toIso8601String(),
            ];
        })->values();
    }
}
