<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Pairs\BorrowRequests;

use App\Domain\BorrowRequests\Actions\BuildBorrowRequestDataAction;
use App\Domain\BorrowRequests\Actions\Pairs\CreatePairBorrowRequestAction;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Shared\Enums\CurrencyCodeEnum;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

final class CreatePairBorrowRequestController extends Controller
{
    public function __construct(
        private readonly CreatePairBorrowRequestAction $action,
        private readonly BuildBorrowRequestDataAction $buildBorrowRequestData,
    ) {
    }

    public function __invoke(Request $request, Pair $pair): JsonResponse
    {
        if (is_string($request->input('currency_code'))) {
            $request->merge(['currency_code' => strtoupper((string) $request->input('currency_code'))]);
        }

        $validated = $request->validate([
            'title' => ['required', 'string', 'max:255'],
            'amount' => ['required', 'numeric', 'gt:0', 'regex:/^\d+(?:\.\d{1,2})?$/'],
            'note' => ['nullable', 'string'],
            'currency_code' => ['nullable', 'string', Rule::in(CurrencyCodeEnum::values())],
        ]);

        $borrowRequest = $this->action->execute(
            pair: $pair,
            actorId: (int) $request->user()->getKey(),
            title: (string) $validated['title'],
            amount: (string) $validated['amount'],
            note: $validated['note'] ?? null,
            currencyCode: CurrencyCodeEnum::from((string) ($validated['currency_code'] ?? CurrencyCodeEnum::UZS->value)),
        );

        return response()->json([
            'data' => $this->buildBorrowRequestData->execute($borrowRequest),
        ], 201);
    }
}
