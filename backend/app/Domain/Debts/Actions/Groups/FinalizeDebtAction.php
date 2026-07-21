<?php

declare(strict_types=1);

namespace App\Domain\Debts\Actions\Groups;

use App\Domain\Debts\Actions\Core\FinalizeDebtCoreAction;
use App\Domain\Debts\Enums\DebtStatusEnum;
use App\Domain\Debts\Models\Debt;
use App\Domain\Debts\Models\DebtParticipant;
use App\Domain\Groups\Models\Group;
use App\Domain\Groups\Models\GroupMember;
use App\Domain\Obligations\Enums\ObligationSourceTypeEnum;
use App\Domain\Obligations\Models\Obligation;
use App\Domain\Shared\Actions\BroadcastScopeUpdateAction;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;
use App\Domain\Shared\Support\Money;
use Throwable;

/**
 * Group wrapper: finalize a debt into participant approval in GROUP scope.
 *
 * Delegates state transition + accepted participant obligation materialization to FinalizeDebtCoreAction.
 */
final readonly class FinalizeDebtAction
{
    public function __construct(
        private FinalizeDebtCoreAction $core,
        private BroadcastScopeUpdateAction $broadcastScopeUpdate,
    ) {}

    /**
     * @return array<string, mixed>
     *
     * @throws Throwable
     */
    public function execute(Group $group, Debt $debt, int $actorId): array
    {
        $debtScopeType = $debt->scope_type instanceof \BackedEnum
            ? $debt->scope_type->value
            : (int) $debt->scope_type;

        if ($debtScopeType !== ScopeTypeEnum::GROUP->value || (int) $debt->scope_id !== (int) $group->id) {
            throw new DomainException(
                message: 'Debt does not belong to this group.',
                status: 404,
                codeKey: 'debt.not_in_group'
            );
        }

        $this->assertGroupMember((int) $group->id, (int) $actorId, 'group.not_member');

        if ((int) $debt->creator_id !== (int) $actorId) {
            throw new DomainException(
                message: 'Only the debt creator can finalize.',
                status: 403,
                codeKey: 'debt.only_creator_allowed'
            );
        }

        if ($debt->status !== DebtStatusEnum::DRAFT) {
            throw new DomainException(
                message: 'Only draft debts can be finalized.',
                status: 409,
                codeKey: 'debt.not_draft'
            );
        }

        $finalized = $this->core->execute(
            scopeType: ScopeTypeEnum::GROUP,
            scopeId: (int) $group->id,
            debt: $debt,
            actorId: (int) $actorId,
        );

        $this->broadcastScopeUpdate->execute(
            scopeType: ScopeTypeEnum::GROUP,
            scopeId: (int) $group->id,
            actorId: (int) $actorId,
            type: 'debt.finalized',
            entityType: 'debt',
            entityId: (int) $finalized->id,
            payload: [
                'status' => (int) $finalized->status->value,
                'mode' => (int) $finalized->mode->value,
                'currency_code' => (string) $finalized->currency_code->value,
                'finalized_amount' => (string) $finalized->finalized_amount,
            ],
        );

        $finalized->load(['participants']);

        $obligations = Obligation::query()
            ->with('allocations')
            ->where('scope_type', ScopeTypeEnum::GROUP->value)
            ->where('scope_id', (int) $group->id)
            ->where('source_type', ObligationSourceTypeEnum::DEBT->value)
            ->where('source_id', (int) $finalized->id)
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
            'id' => (int) $finalized->id,
            'scope_type' => (int) ($finalized->scope_type instanceof \BackedEnum ? $finalized->scope_type->value : (int) $finalized->scope_type),
            'scope_id' => (int) $finalized->scope_id,
            'creator_id' => (int) $finalized->creator_id,
            'borrower_id' => (int) $finalized->borrower_id,
            'mode' => (int) $finalized->mode->value,
            'currency_code' => (string) $finalized->currency_code->value,
            'title' => (string) $finalized->title,
            'note' => $finalized->note,
            'period' => $finalized->period,
            'due_date' => $finalized->due_date?->toDateString(),
            'legalization_requested' => (bool) $finalized->legalization_requested,
            'split_type' => (int) ($finalized->split_type instanceof \BackedEnum ? $finalized->split_type->value : (int) $finalized->split_type),
            'status' => (int) $finalized->status->value,
            'finalized_amount' => $finalized->finalized_amount,
            'finalized_at' => $finalized->finalized_at?->toIso8601String(),
            'participants' => $finalized->participants->map(static fn (DebtParticipant $p) => [
                'user_id' => (int) $p->user_id,
                'planned_amount' => (string) $p->planned_amount,
                'status' => (int) $p->status->value,
            ])->values()->all(),
            'obligations' => $obligations,
        ];
    }

    private function assertGroupMember(int $groupId, int $userId, string $code): void
    {
        $exists = GroupMember::query()
            ->where('group_id', $groupId)
            ->where('user_id', $userId)
            ->whereNull('left_at')
            ->exists();

        if (! $exists) {
            throw new DomainException(
                message: 'User is not a member of this group.',
                status: 403,
                codeKey: $code
            );
        }
    }
}
