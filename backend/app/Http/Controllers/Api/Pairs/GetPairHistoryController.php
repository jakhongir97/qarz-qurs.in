<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Pairs;

use App\Domain\Pairs\Actions\GetPairDueSummaryAction;
use App\Domain\Pairs\Actions\GetPairHistoryAction;
use App\Domain\Pairs\Actions\ShowPairAction;
use App\Domain\Pairs\Models\Pair;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

final class GetPairHistoryController extends Controller
{
    public function __construct(
        private readonly ShowPairAction $showPair,
        private readonly GetPairDueSummaryAction $getPairDueSummary,
        private readonly GetPairHistoryAction $getPairHistory,
    ) {}

    public function __invoke(Request $request, Pair $pair): JsonResponse
    {
        $validated = $request->validate([
            'limit' => ['nullable', 'integer', 'min:1', 'max:100'],
            'cursor' => ['nullable', 'string', 'max:512'],
        ]);
        $actorId = (int) $request->user()->getKey();
        $history = $this->getPairHistory->execute(
            pair: $pair,
            actorId: $actorId,
            limit: isset($validated['limit']) ? (int) $validated['limit'] : null,
            cursor: $validated['cursor'] ?? null,
        );

        return response()->json([
            'pair' => $this->showPair->execute(actorId: $actorId, pair: $pair),
            'due' => $this->getPairDueSummary->execute(actorId: $actorId, pair: $pair),
            'data' => $history['data'],
            'pagination' => $history['pagination'],
        ]);
    }
}
