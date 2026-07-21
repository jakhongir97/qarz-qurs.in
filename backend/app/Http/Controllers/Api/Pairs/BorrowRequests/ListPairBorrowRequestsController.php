<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Pairs\BorrowRequests;

use App\Domain\BorrowRequests\Actions\BuildBorrowRequestDataAction;
use App\Domain\BorrowRequests\Actions\Pairs\ListPairBorrowRequestsAction;
use App\Domain\BorrowRequests\Models\BorrowRequest;
use App\Domain\Pairs\Models\Pair;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

final class ListPairBorrowRequestsController extends Controller
{
    public function __construct(
        private readonly ListPairBorrowRequestsAction $action,
        private readonly BuildBorrowRequestDataAction $buildBorrowRequestData,
    ) {
    }

    public function __invoke(Request $request, Pair $pair): JsonResponse
    {
        $borrowRequests = $this->action->execute(
            pair: $pair,
            actorId: (int) $request->user()->getKey(),
        );

        return response()->json([
            'data' => $borrowRequests
                ->map(fn (BorrowRequest $borrowRequest): array => $this->buildBorrowRequestData->execute($borrowRequest, false))
                ->values()
                ->all(),
        ]);
    }
}
