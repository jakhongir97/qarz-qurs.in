<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Pairs\ObligationConsolidations;

use App\Domain\ObligationConsolidations\Actions\CreatePairObligationConsolidationProposalAction;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Shared\Enums\CurrencyCodeEnum;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

final class CreatePairObligationConsolidationController extends Controller
{
    public function __construct(
        private readonly CreatePairObligationConsolidationProposalAction $action,
    ) {
    }

    public function __invoke(Request $request, Pair $pair): JsonResponse
    {
        $validated = $request->validate([
            'target_currency_code' => ['required', 'string', Rule::in(CurrencyCodeEnum::values())],
            'obligation_ids' => ['nullable', 'array'],
            'obligation_ids.*' => ['integer', 'min:1'],
            'title' => ['nullable', 'string', 'max:255'],
            'due_date' => ['nullable', 'date_format:Y-m-d'],
        ]);

        return response()->json([
            'data' => $this->action->execute(
                pair: $pair,
                actorId: (int) $request->user()->getKey(),
                targetCurrency: CurrencyCodeEnum::from((string) $validated['target_currency_code']),
                obligationIds: $validated['obligation_ids'] ?? null,
                title: $validated['title'] ?? null,
                dueDate: $validated['due_date'] ?? null,
            ),
        ], 201);
    }
}
