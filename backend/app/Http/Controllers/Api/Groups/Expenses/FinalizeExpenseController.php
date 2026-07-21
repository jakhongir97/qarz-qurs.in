<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Groups\Expenses;

use App\Domain\Expenses\Actions\Groups\FinalizeExpenseAction;
use App\Domain\Expenses\Models\Expense;
use App\Domain\Groups\Models\Group;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;
use Throwable;

final class FinalizeExpenseController extends Controller
{
    /**
     * @param Request $request
     * @param Group $group
     * @param Expense $expense
     * @param FinalizeExpenseAction $action
     * @return JsonResponse
     * @throws Throwable
     */
    public function __invoke(Request $request, Group $group, Expense $expense, FinalizeExpenseAction $action): JsonResponse
    {
        $this->authorize('view', $group);

        $userId = (int) $request->user()->getKey();

        $result = $action->execute(
            group: $group,
            expense: $expense,
            userId: $userId,
        );

        return response()->json($result, Response::HTTP_OK);
    }
}
