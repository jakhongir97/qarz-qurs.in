<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Groups\Expenses;

use App\Domain\Expenses\Actions\Groups\ShowExpenseAction;
use App\Domain\Expenses\Models\Expense;
use App\Domain\Groups\Models\Group;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Symfony\Component\HttpFoundation\Response;

final class ShowExpenseController extends Controller
{
    /**
     * @param Group $group
     * @param Expense $expense
     * @param ShowExpenseAction $action
     * @return JsonResponse
     */
    public function __invoke(Group $group, Expense $expense, ShowExpenseAction $action): JsonResponse
    {
        $this->authorize('view', $group);

        $userId = (int) request()->user()->getKey();

        $data = $action->execute($group, $expense, $userId);

        return response()->json($data, Response::HTTP_OK);
    }
}
