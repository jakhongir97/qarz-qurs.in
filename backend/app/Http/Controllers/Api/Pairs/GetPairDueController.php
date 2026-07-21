<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Pairs;

use App\Domain\Pairs\Actions\GetPairDueSummaryAction;
use App\Domain\Pairs\Models\Pair;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

final class GetPairDueController extends Controller
{
    public function __construct(
        private readonly GetPairDueSummaryAction $action,
    ) {
    }

    public function __invoke(Request $request, Pair $pair): JsonResponse
    {
        $actorId = (int) $request->user()->getKey();

        return response()->json([
            'data' => $this->action->execute(actorId: $actorId, pair: $pair),
        ]);
    }
}
