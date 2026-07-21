<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Pairs\Debts;

use App\Domain\Debts\Actions\Pairs\DeletePairDebtAction;
use App\Domain\Debts\Models\Debt;
use App\Domain\Pairs\Models\Pair;
use App\Http\Controllers\Controller;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Throwable;

final class DeletePairDebtController extends Controller
{
    /**
     * @throws Throwable
     */
    public function __invoke(Request $request, Pair $pair, Debt $debt, DeletePairDebtAction $action): Response
    {
        $action->execute(
            pair: $pair,
            debt: $debt,
            actorId: (int) $request->user()->getKey(),
        );

        return response()->noContent();
    }
}
