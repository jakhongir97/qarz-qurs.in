<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Groups\Expenses;

use App\Domain\Expenses\Actions\Groups\CreateExpenseAction;
use App\Domain\Groups\Models\Group;
use App\Domain\Shared\Support\Money;
use App\Http\Controllers\Controller;
use App\Http\Requests\Api\Expenses\CreateExpenseRequest;
use Illuminate\Http\JsonResponse;
use Symfony\Component\HttpFoundation\Response;
use Throwable;

/**
 * Creates a DRAFT expense within a group.
 *
 * MVP responsibilities:
 * - Creates the expense in DRAFT state
 * - Validates participants, split type, and planned_amount
 * - Does NOT compute final shares or settlements (handled on finalize)
 */
final class CreateExpenseController extends Controller
{
    /**
     * @throws Throwable
     */
    public function __invoke(
        CreateExpenseRequest $request,
        Group $group,
        CreateExpenseAction $action
    ): JsonResponse {
        $this->authorize('view', $group);

        $expense = $action->execute(
            group: $group,
            creatorId: (int) $request->user()->getKey(),
            data: $request->validated(),
        );

        return response()->json([
            'data' => [
                'id' => $expense->id,
                'scope_type' => $expense->scope_type instanceof \BackedEnum ? $expense->scope_type->value : (int) $expense->scope_type,
                'scope_id' => (int) $expense->scope_id,
                'creator_id' => $expense->creator_id,
                'paid_by_user_id' => $expense->paid_by_user_id === null ? null : (int) $expense->paid_by_user_id,
                'title' => (string) $expense->title,
                'note' => $expense->note,
                'period' => $expense->period,
                'due_date' => $expense->due_date?->toDateString(),
                'legalization_requested' => (bool) $expense->legalization_requested,
                'currency_code' => $expense->currency_code->value,
                'status' => $expense->status->value,
                'split_type' => $expense->split_type->value,
                'planned_amount' => Money::fromMinor((int) $expense->planned_amount),
                'total_paid' => Money::fromMinor((int) ($expense->total_paid ?? 0)),
                'created_at' => $expense->created_at?->toIso8601String(),
            ],
        ], Response::HTTP_CREATED);
    }
}
