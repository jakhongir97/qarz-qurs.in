<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Groups\Expenses;

use App\Domain\Expenses\Actions\Groups\ListExpensePaymentsAction;
use App\Domain\Expenses\Models\Expense;
use App\Domain\Groups\Models\Group;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

final class ListExpensePaymentsController extends Controller
{
    public function __invoke(Request $request, Group $group, Expense $expense, ListExpensePaymentsAction $action): JsonResponse
    {
        $this->authorize('view', $group);

        $userId = (int) $request->user()->getKey();

        $data = $action->execute(
            group: $group,
            expense: $expense,
            userId: $userId
        );

        return response()->json(['data' => $data]);
    }
}
