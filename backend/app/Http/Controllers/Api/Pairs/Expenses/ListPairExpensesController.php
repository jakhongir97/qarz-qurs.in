<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Pairs\Expenses;

use App\Domain\Expenses\Actions\Pairs\ListPairExpensesAction;
use App\Domain\Expenses\Models\Expense;
use App\Domain\Obligations\Support\OverdueBucket;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Shared\Support\Money;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

final class ListPairExpensesController extends Controller
{
    public function __construct(
        private readonly ListPairExpensesAction $action,
    ) {}

    public function __invoke(Request $request, Pair $pair): JsonResponse
    {
        $actorId = (int) $request->user()->getKey();

        $expenses = $this->action->execute(
            pair: $pair,
            actorId: $actorId
        );

        return response()->json([
            'data' => $expenses
                ->map(static fn (Expense $expense): array => [
                    'id' => (int) $expense->id,
                    'scope_type' => (int) ($expense->scope_type instanceof \BackedEnum ? $expense->scope_type->value : (int) $expense->scope_type),
                    'scope_id' => (int) $expense->scope_id,
                    'creator_id' => (int) $expense->creator_id,
                    'paid_by_user_id' => $expense->paid_by_user_id === null ? null : (int) $expense->paid_by_user_id,
                    'title' => (string) $expense->title,
                    'note' => $expense->note,
                    'period' => $expense->period,
                    'due_date' => $expense->due_date?->toDateString(),
                    'legalization_requested' => (bool) $expense->legalization_requested,
                    'overdue' => OverdueBucket::fromDueDate($expense->due_date, $expense->settled_at !== null),
                    'currency_code' => (string) $expense->currency_code->value,
                    'status' => (int) $expense->status->value,
                    'split_type' => (int) $expense->split_type->value,
                    'bundle_id' => $expense->bundle_id === null ? null : (int) $expense->bundle_id,
                    'planned_amount' => Money::fromMinor((int) $expense->planned_amount),
                    'total_paid' => Money::fromMinor((int) ($expense->total_paid ?? 0)),
                    'finalized_at' => $expense->finalized_at?->toIso8601String(),
                    'settled_at' => $expense->settled_at?->toIso8601String(),
                    'created_at' => $expense->created_at?->toIso8601String(),
                ])
                ->values(),
        ]);
    }
}
