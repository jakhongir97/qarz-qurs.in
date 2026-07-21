<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Pairs\BorrowRequests;

use App\Domain\BorrowRequests\Actions\BuildBorrowRequestDataAction;
use App\Domain\BorrowRequests\Actions\Pairs\StartPairBorrowRequestDisbursementAction;
use App\Domain\BorrowRequests\Enums\BorrowRequestDisbursementMethodEnum;
use App\Domain\BorrowRequests\Models\BorrowRequest;
use App\Domain\Pairs\Models\Pair;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

final class StartBorrowRequestDisbursementController extends Controller
{
    public function __construct(
        private readonly StartPairBorrowRequestDisbursementAction $action,
        private readonly BuildBorrowRequestDataAction $buildBorrowRequestData,
    ) {
    }

    public function __invoke(Request $request, Pair $pair, BorrowRequest $borrowRequest): JsonResponse
    {
        $validated = $request->validate([
            'method' => ['required', 'integer', Rule::in(array_column(BorrowRequestDisbursementMethodEnum::cases(), 'value'))],
        ]);

        $borrowRequest = $this->action->execute(
            pair: $pair,
            borrowRequest: $borrowRequest,
            actorId: (int) $request->user()->getKey(),
            method: BorrowRequestDisbursementMethodEnum::from((int) $validated['method']),
        );

        return response()->json([
            'data' => $this->buildBorrowRequestData->execute($borrowRequest),
        ]);
    }
}
