<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Pairs\Expenses;

use App\Domain\Expenses\Actions\Pairs\ClosePairExpenseAction;
use App\Domain\Expenses\Models\Expense;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Shared\Support\Money;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

final class ClosePairExpenseController extends Controller
{
    public function __construct(
        private readonly ClosePairExpenseAction $action,
    ) {}

    public function __invoke(Request $request, Pair $pair, Expense $expense): JsonResponse
    {
        /** @var int $actorId */
        $actorId = (int) $request->user()->id;

        $closed = $this->action->execute(
            pair: $pair,
            expense: $expense,
            actorId: $actorId,
        );

        return response()->json([
            'data' => [
                'id' => (int) $closed->id,
                'scope_type' => (int) ($closed->scope_type instanceof \BackedEnum ? $closed->scope_type->value : (int) $closed->scope_type),
                'scope_id' => (int) $closed->scope_id,
                'creator_id' => (int) $closed->creator_id,
                'paid_by_user_id' => $closed->paid_by_user_id === null ? null : (int) $closed->paid_by_user_id,
                'title' => (string) $closed->title,
                'note' => $closed->note,
                'period' => $closed->period,
                'due_date' => $closed->due_date?->toDateString(),
                'legalization_requested' => (bool) $closed->legalization_requested,
                'currency_code' => (string) $closed->currency_code->value,
                'status' => (int) $closed->status->value,
                'split_type' => (int) $closed->split_type->value,
                'bundle_id' => $closed->bundle_id === null ? null : (int) $closed->bundle_id,
                'planned_amount' => Money::fromMinor((int) $closed->planned_amount),
                'total_paid' => Money::fromMinor((int) ($closed->total_paid ?? 0)),
                'finalized_at' => $closed->finalized_at?->toIso8601String(),
                'settled_at' => $closed->settled_at?->toIso8601String(),
                'created_at' => $closed->created_at?->toIso8601String(),
            ],
        ]);
    }
}
