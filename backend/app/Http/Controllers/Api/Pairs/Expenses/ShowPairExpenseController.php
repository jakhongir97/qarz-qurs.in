<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Pairs\Expenses;

use App\Domain\Expenses\Actions\Pairs\ShowPairExpenseAction;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Expenses\Models\Expense;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

final class ShowPairExpenseController extends Controller
{
    public function __construct(
        private readonly ShowPairExpenseAction $action,
    ) {
    }

    public function __invoke(Request $request, Pair $pair, Expense $expense): JsonResponse
    {
        $actorId = (int) $request->user()->getKey();

        $expense = $this->action->execute(
            pair: $pair,
            expense: $expense,
            actorId: $actorId,
        );

        return response()->json([
            'data' => $expense,
        ]);
    }
}
