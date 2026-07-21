<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Groups\Expenses;

use App\Domain\Expenses\Actions\Groups\CloseExpenseAction;
use App\Domain\Expenses\Models\Expense;
use App\Domain\Groups\Models\Group;
use App\Domain\Shared\Support\Money;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Throwable;

final class CloseExpenseController extends Controller
{
    /**
     * @throws Throwable
     */
    public function __invoke(Request $request, Group $group, Expense $expense, CloseExpenseAction $action): JsonResponse
    {
        $this->authorize('view', $group);

        $userId = (int) $request->user()->getKey();

        $expense = $action->execute(
            group: $group,
            expense: $expense,
            actorId: $userId,
        );

        return response()->json([
            'data' => [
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
                'currency_code' => (string) $expense->currency_code->value,
                'status' => (int) $expense->status->value,
                'split_type' => (int) $expense->split_type->value,
                'bundle_id' => $expense->bundle_id === null ? null : (int) $expense->bundle_id,
                'planned_amount' => Money::fromMinor((int) $expense->planned_amount),
                'total_paid' => Money::fromMinor((int) ($expense->total_paid ?? 0)),
                'finalized_at' => $expense->finalized_at?->toIso8601String(),
                'settled_at' => $expense->settled_at?->toIso8601String(),
                'created_at' => $expense->created_at?->toIso8601String(),
            ],
        ]);
    }
}
