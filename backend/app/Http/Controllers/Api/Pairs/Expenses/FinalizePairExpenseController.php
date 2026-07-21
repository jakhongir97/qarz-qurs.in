<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Pairs\Expenses;

use App\Domain\Expenses\Actions\Pairs\FinalizePairExpenseAction;
use App\Domain\Expenses\Models\Expense;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Shared\Support\Money;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

final class FinalizePairExpenseController extends Controller
{
    public function __construct(
        private readonly FinalizePairExpenseAction $action,
    ) {}

    public function __invoke(Request $request, Pair $pair, Expense $expense): JsonResponse
    {
        $actorId = (int) $request->user()->getKey();

        $result = $this->action->execute(
            pair: $pair,
            expense: $expense,
            actorId: $actorId,
        );

        return response()->json([
            'data' => [
                'id' => (int) $result->id,
                'scope_type' => (int) ($result->scope_type instanceof \BackedEnum ? $result->scope_type->value : (int) $result->scope_type),
                'scope_id' => (int) $result->scope_id,
                'creator_id' => (int) $result->creator_id,
                'paid_by_user_id' => $result->paid_by_user_id === null ? null : (int) $result->paid_by_user_id,
                'title' => (string) $result->title,
                'note' => $result->note,
                'period' => $result->period,
                'due_date' => $result->due_date?->toDateString(),
                'legalization_requested' => (bool) $result->legalization_requested,
                'currency_code' => (string) $result->currency_code->value,
                'status' => (int) $result->status->value,
                'split_type' => (int) $result->split_type->value,
                'bundle_id' => $result->bundle_id === null ? null : (int) $result->bundle_id,
                'planned_amount' => Money::fromMinor((int) $result->planned_amount),
                'total_paid' => Money::fromMinor((int) ($result->total_paid ?? 0)),
                'finalized_at' => $result->finalized_at?->toIso8601String(),
                'settled_at' => $result->settled_at?->toIso8601String(),
                'created_at' => $result->created_at?->toIso8601String(),
            ],
        ]);
    }
}
