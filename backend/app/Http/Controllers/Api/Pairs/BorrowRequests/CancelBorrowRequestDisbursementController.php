<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Pairs\BorrowRequests;

use App\Domain\BorrowRequests\Actions\BuildBorrowRequestDataAction;
use App\Domain\BorrowRequests\Actions\Pairs\CancelPairBorrowRequestDisbursementAction;
use App\Domain\BorrowRequests\Models\BorrowRequest;
use App\Domain\Pairs\Models\Pair;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

final class CancelBorrowRequestDisbursementController extends Controller
{
    public function __construct(
        private readonly CancelPairBorrowRequestDisbursementAction $action,
        private readonly BuildBorrowRequestDataAction $buildBorrowRequestData,
    ) {
    }

    public function __invoke(Request $request, Pair $pair, BorrowRequest $borrowRequest): JsonResponse
    {
        $validated = $request->validate([
            'reason' => ['nullable', 'string', 'max:500'],
        ]);

        $borrowRequest = $this->action->execute(
            pair: $pair,
            borrowRequest: $borrowRequest,
            actorId: (int) $request->user()->getKey(),
            reason: isset($validated['reason']) ? (string) $validated['reason'] : null,
        );

        return response()->json([
            'data' => $this->buildBorrowRequestData->execute($borrowRequest),
        ]);
    }
}
