<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Groups\Expenses;

use App\Domain\Expenses\Actions\Groups\ListGroupExpensesAction;
use App\Domain\Groups\Models\Group;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Symfony\Component\HttpFoundation\Response;

final class ListGroupExpensesController extends Controller
{
    public function __invoke(Group $group, ListGroupExpensesAction $action): JsonResponse
    {
        $this->authorize('view', $group);

        $userId = (int) request()->user()->getKey();

        $expenses = $action->execute($group, $userId);

        return response()->json([
            'data' => $expenses,
        ], Response::HTTP_OK);
    }
}
