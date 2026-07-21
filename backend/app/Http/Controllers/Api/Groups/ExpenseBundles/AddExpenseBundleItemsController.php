<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Groups\ExpenseBundles;

use App\Domain\ExpenseBundles\Actions\AddExpenseBundleItemsAction;
use App\Domain\ExpenseBundles\Models\ExpenseBundle;
use App\Domain\Groups\Models\Group;
use App\Http\Controllers\Controller;
use App\Http\Requests\Api\ExpenseBundles\AddExpenseBundleItemsRequest;
use Illuminate\Http\JsonResponse;
use Throwable;

final class AddExpenseBundleItemsController extends Controller
{
    /**
     * @param AddExpenseBundleItemsRequest $request
     * @param Group $group
     * @param ExpenseBundle $bundle
     * @param AddExpenseBundleItemsAction $action
     * @return JsonResponse
     * @throws Throwable
     */
    public function __invoke(
        AddExpenseBundleItemsRequest $request,
        Group $group,
        ExpenseBundle $bundle,
        AddExpenseBundleItemsAction $action
    ): JsonResponse {
        $this->authorize('view', $group);

        $userId = (int) $request->user()->getKey();

        /** @var array<int, int|string> $rawExpenseIds */
        $rawExpenseIds = $request->validated('expense_ids');

        /** @var int[] $expenseIds */
        $expenseIds = array_map('intval', $rawExpenseIds);

        $result = $action->execute(
            group: $group,
            bundle: $bundle,
            userId: $userId,
            expenseIds: $expenseIds
        );

        return response()->json(['data' => $result], 200);
    }
}
