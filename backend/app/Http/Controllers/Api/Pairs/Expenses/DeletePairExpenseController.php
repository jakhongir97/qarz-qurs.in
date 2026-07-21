<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Pairs\Expenses;

use App\Domain\Expenses\Actions\Pairs\DeletePairExpenseAction;
use App\Domain\Expenses\Models\Expense;
use App\Domain\Pairs\Models\Pair;
use App\Http\Controllers\Controller;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Throwable;

final class DeletePairExpenseController extends Controller
{
    /**
     * @throws Throwable
     */
    public function __invoke(Request $request, Pair $pair, Expense $expense, DeletePairExpenseAction $action): Response
    {
        $action->execute(
            pair: $pair,
            expense: $expense,
            actorId: (int) $request->user()->getKey(),
        );

        return response()->noContent();
    }
}
