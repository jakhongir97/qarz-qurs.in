<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Pairs\Debts;

use App\Domain\Debts\Actions\Pairs\FinalizePairDebtAction;
use App\Domain\Debts\Models\Debt;
use App\Domain\Pairs\Models\Pair;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

final class FinalizePairDebtController extends Controller
{
    public function __construct(
        private readonly FinalizePairDebtAction $action,
    ) {}

    public function __invoke(Request $request, Pair $pair, Debt $debt): JsonResponse
    {
        $actorId = (int) $request->user()->getKey();

        $finalized = $this->action->execute(
            pair: $pair,
            debt: $debt,
            actorId: $actorId,
        );

        return response()->json([
            'data' => [
                'id' => (int) $finalized->id,
                'scope_type' => (int) ($finalized->scope_type instanceof \BackedEnum ? $finalized->scope_type->value : (int) $finalized->scope_type),
                'scope_id' => (int) $finalized->scope_id,
                'creator_id' => (int) $finalized->creator_id,
                'borrower_id' => (int) $finalized->borrower_id,
                'title' => (string) $finalized->title,
                'note' => $finalized->note,
                'period' => $finalized->period,
                'due_date' => $finalized->due_date?->toDateString(),
                'legalization_requested' => (bool) $finalized->legalization_requested,
                'mode' => (int) $finalized->mode->value,
                'currency_code' => (string) $finalized->currency_code->value,
                'split_type' => (int) $finalized->split_type->value,
                'status' => (int) $finalized->status->value,
                'finalized_amount' => $finalized->finalized_amount,
                'finalized_at' => $finalized->finalized_at?->toIso8601String(),
                'created_at' => $finalized->created_at?->toIso8601String(),
            ],
        ]);
    }
}
