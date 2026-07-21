<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Pairs;

use App\Domain\Pairs\Actions\ShowPairAction;
use App\Domain\Pairs\Models\Pair;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

final class ShowPairController extends Controller
{
    public function __invoke(Request $request, Pair $pair, ShowPairAction $action): JsonResponse
    {
        $actorId = (int) $request->user()->getKey();

        return response()->json([
            'pair' => $action->execute(actorId: $actorId, pair: $pair),
        ]);
    }
}
