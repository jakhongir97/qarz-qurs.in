<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Pairs\Debts;

use App\Domain\Debts\Actions\Pairs\ShowPairDebtAction;
use App\Domain\Debts\Enums\DebtParticipantStatusEnum;
use App\Domain\Debts\Models\Debt;
use App\Domain\Obligations\Actions\BuildObligationAcceptanceDocumentAction;
use App\Domain\Obligations\Enums\ObligationSourceTypeEnum;
use App\Domain\Obligations\Models\Obligation;
use App\Domain\Obligations\Support\OverdueBucket;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Support\Money;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

final class ShowPairDebtController extends Controller
{
    public function __construct(
        private readonly ShowPairDebtAction $action,
        private readonly BuildObligationAcceptanceDocumentAction $buildAcceptanceDocument,
    ) {}

    public function __invoke(Request $request, Pair $pair, Debt $debt): JsonResponse
    {
        $actorId = (int) $request->user()->getKey();

        $debt = $this->action->execute(
            pair: $pair,
            debt: $debt,
            actorId: $actorId,
        );

        $debt->loadMissing(['participants.user']);
        $actorParticipant = $debt->participants
            ->first(static fn ($participant): bool => (int) $participant->user_id === $actorId);
        $acceptanceDocument = $actorParticipant !== null
            && $actorParticipant->status === DebtParticipantStatusEnum::PENDING
            ? $this->buildAcceptanceDocument->forDebt($debt, $actorId)
            : null;
        $settled = $debt->settled_at !== null;

        $obligations = Obligation::query()
            ->with('allocations')
            ->where('scope_type', ScopeTypeEnum::PAIR->value)
            ->where('scope_id', (int) $pair->id)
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

        return response()->json([
            'data' => [
                'id' => (int) $debt->id,
                'scope_type' => (int) ($debt->scope_type instanceof \BackedEnum ? $debt->scope_type->value : (int) $debt->scope_type),
                'scope_id' => (int) $debt->scope_id,
                'creator_id' => (int) $debt->creator_id,
                'borrower_id' => (int) $debt->borrower_id,
                'title' => (string) $debt->title,
                'note' => $debt->note,
                'period' => $debt->period,
                'due_date' => $debt->due_date?->toDateString(),
                'legalization_requested' => (bool) $debt->legalization_requested,
                'overdue' => OverdueBucket::fromDueDate($debt->due_date, $settled),
                'mode' => (int) $debt->mode->value,
                'currency_code' => (string) $debt->currency_code->value,
                'status' => (int) $debt->status->value,
                'finalized_amount' => $debt->finalized_amount,
                'finalized_at' => $debt->finalized_at?->toIso8601String(),
                'acceptance_document' => $acceptanceDocument,
                'participants' => $debt->participants->map(static fn ($p) => [
                    'user_id' => (int) $p->user_id,
                    'full_name' => trim((string) ($p->user?->first_name ?? '').' '.(string) ($p->user?->last_name ?? '')),
                    'planned_amount' => (string) $p->planned_amount,
                    'status' => (int) $p->status->value,
                    'status_label' => $p->status->label(),
                ])->values()->all(),
                'obligations' => $obligations,
                'settled_at' => $debt->settled_at?->toIso8601String(),
                'created_at' => $debt->created_at?->toIso8601String(),
            ],
        ]);
    }
}
