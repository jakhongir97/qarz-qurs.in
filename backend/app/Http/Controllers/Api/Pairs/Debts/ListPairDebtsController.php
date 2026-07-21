<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Pairs\Debts;

use App\Domain\Debts\Actions\Pairs\ListPairDebtsAction;
use App\Domain\Pairs\Models\Pair;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

final class ListPairDebtsController extends Controller
{
    public function __construct(
        private readonly ListPairDebtsAction $action,
    ) {
    }

    public function __invoke(Request $request, Pair $pair): JsonResponse
    {
        $actorId = (int) $request->user()->getKey();

        $debts = $this->action->execute(
            pair: $pair,
            actorId: $actorId,
        );

        return response()->json([
            'data' => $debts,
        ]);
    }
}
