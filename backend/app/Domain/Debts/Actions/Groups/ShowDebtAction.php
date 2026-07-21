<?php

declare(strict_types=1);

namespace App\Domain\Debts\Actions\Groups;

use App\Domain\Debts\Actions\Core\ShowDebtCoreAction;
use App\Domain\Debts\Enums\DebtParticipantStatusEnum;
use App\Domain\Debts\Models\Debt;
use App\Domain\Debts\Models\DebtParticipant;
use App\Domain\Groups\Models\Group;
use App\Domain\Groups\Models\GroupMember;
use App\Domain\Obligations\Actions\BuildObligationAcceptanceDocumentAction;
use App\Domain\Obligations\Enums\ObligationSourceTypeEnum;
use App\Domain\Obligations\Models\Obligation;
use App\Domain\Obligations\Support\OverdueBucket;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;
use App\Domain\Shared\Support\Money;

final readonly class ShowDebtAction
{
    public function __construct(
        private ShowDebtCoreAction $core,
        private BuildObligationAcceptanceDocumentAction $buildAcceptanceDocument,
    ) {}

    /**
     * @return array<string, mixed>
     */
    public function execute(Group $group, Debt $debt, int $actorId): array
    {
        $isMember = GroupMember::query()
            ->where('group_id', $group->id)
            ->where('user_id', $actorId)
            ->whereNull('left_at')
            ->exists();

        if (! $isMember) {
            throw new DomainException(
                message: 'You are not a member of this group.',
                status: 403,
                codeKey: 'group.not_member'
            );
        }

        $debt = $this->core->execute(
            scopeType: ScopeTypeEnum::GROUP,
            scopeId: (int) $group->id,
            debt: $debt,
        );

        $debt->load(['participants.user']);
        $actorParticipant = $debt->participants
            ->first(static fn (DebtParticipant $participant): bool => (int) $participant->user_id === $actorId);
        $acceptanceDocument = $actorParticipant !== null
            && $actorParticipant->status === DebtParticipantStatusEnum::PENDING
            ? $this->buildAcceptanceDocument->forDebt($debt, $actorId)
            : null;
        $settled = $debt->settled_at !== null;

        $obligations = Obligation::query()
            ->with('allocations')
            ->where('scope_type', ScopeTypeEnum::GROUP->value)
            ->where('scope_id', $group->id)
            ->where('source_type', ObligationSourceTypeEnum::DEBT->value)
            ->where('source_id', (int) $debt->id)
            ->orderBy('id')
            ->get()
            ->map(static function (Obligation $o): array {
                $paid = (int) $o->allocations->sum('amount');
                $remaining = max(((int) $o->amount) - $paid, 0);

                return [
                    'id' => (int) $o->id,
                    'creditor_id' => (int) $o->creditor_id,
                    'debtor_id' => (int) $o->debtor_id,
                    'currency_code' => (string) $o->currency_code->value,
                    'amount' => Money::fromMinor((int) $o->amount),
                    'amount_paid' => Money::fromMinor($paid),
                    'remaining_amount' => Money::fromMinor($remaining),
                    'status' => (int) $o->statusEnum()->value,
                    'settled_at' => $o->settled_at?->toIso8601String(),
                    'created_at' => $o->created_at?->toIso8601String(),
                ];
            })
            ->values()
            ->all();

        return [
            'id' => (int) $debt->id,
            'scope_type' => ($debt->scope_type instanceof \BackedEnum) ? $debt->scope_type->value : (int) $debt->scope_type,
            'scope_id' => (int) $debt->scope_id,
            'creator_id' => (int) $debt->creator_id,
            'borrower_id' => (int) $debt->borrower_id,
            'mode' => $debt->mode->value,
            'currency_code' => $debt->currency_code->value,
            'title' => (string) $debt->title,
            'note' => $debt->note,
            'period' => $debt->period,
            'due_date' => $debt->due_date?->toDateString(),
            'legalization_requested' => (bool) $debt->legalization_requested,
            'overdue' => OverdueBucket::fromDueDate($debt->due_date, $settled),
            'split_type' => ($debt->split_type instanceof \BackedEnum) ? $debt->split_type->value : (int) $debt->split_type,
            'status' => $debt->status->value,
            'finalized_amount' => $debt->finalized_amount,
            'finalized_at' => $debt->finalized_at?->toIso8601String(),
            'settled_at' => $debt->settled_at?->toIso8601String(),
            'created_at' => $debt->created_at?->toIso8601String(),
            'acceptance_document' => $acceptanceDocument,
            'participants' => $debt->participants->map(static fn (DebtParticipant $p) => [
                'user_id' => $p->user_id,
                'full_name' => $p->user->full_name,
                'planned_amount' => (string) $p->planned_amount,
                'status' => $p->status->value,
                'status_label' => $p->status->label(),
            ])->values()->all(),
            'obligations' => $obligations,
        ];
    }
}
