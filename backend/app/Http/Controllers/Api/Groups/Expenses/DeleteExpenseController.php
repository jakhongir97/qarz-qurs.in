<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Groups\Expenses;

use App\Domain\Expenses\Actions\Groups\DeleteExpenseAction;
use App\Domain\Expenses\Models\Expense;
use App\Domain\Groups\Models\Group;
use App\Http\Controllers\Controller;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Throwable;

final class DeleteExpenseController extends Controller
{
    /**
     * @throws Throwable
     */
    public function __invoke(Request $request, Group $group, Expense $expense, DeleteExpenseAction $action): Response
    {
        $this->authorize('view', $group);

        $action->execute(
            group: $group,
            expense: $expense,
            actorId: (int) $request->user()->getKey(),
        );

        return response()->noContent();
    }
}
