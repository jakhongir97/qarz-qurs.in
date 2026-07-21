<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Pairs\BorrowRequests;

use App\Domain\BorrowRequests\Actions\BuildBorrowRequestDataAction;
use App\Domain\BorrowRequests\Actions\Pairs\MarkBorrowRequestCashHandedOverAction;
use App\Domain\BorrowRequests\Models\BorrowRequest;
use App\Domain\Pairs\Models\Pair;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

final class MarkBorrowRequestCashHandedOverController extends Controller
{
    public function __construct(
        private readonly MarkBorrowRequestCashHandedOverAction $action,
        private readonly BuildBorrowRequestDataAction $buildBorrowRequestData,
    ) {
    }

    public function __invoke(Request $request, Pair $pair, BorrowRequest $borrowRequest): JsonResponse
    {
        $borrowRequest = $this->action->execute(
            pair: $pair,
            borrowRequest: $borrowRequest,
            actorId: (int) $request->user()->getKey(),
        );

        return response()->json([
            'data' => $this->buildBorrowRequestData->execute($borrowRequest),
        ]);
    }
}
