<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Pairs\ObligationConsolidations;

use App\Domain\ObligationConsolidations\Actions\ListPairObligationConsolidationProposalsAction;
use App\Domain\Pairs\Models\Pair;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

final class ListPairObligationConsolidationsController extends Controller
{
    public function __construct(
        private readonly ListPairObligationConsolidationProposalsAction $action,
    ) {
    }

    public function __invoke(Request $request, Pair $pair): JsonResponse
    {
        return response()->json([
            'data' => $this->action->execute(
                pair: $pair,
                actorId: (int) $request->user()->getKey(),
            ),
        ]);
    }
}
