<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\User;

use App\Domain\Obligations\Enums\ObligationSourceTypeEnum;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Users\Actions\ListCurrentUserBalanceItemsAction;
use App\Domain\Users\Enums\UserBalanceTypeEnum;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

final class ListCurrentUserBalanceItemsController extends Controller
{
    public function __construct(
        private readonly ListCurrentUserBalanceItemsAction $action,
    ) {
    }

    public function __invoke(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'type' => ['required', 'string', Rule::in(array_column(UserBalanceTypeEnum::cases(), 'value'))],
            'scope_type' => ['nullable', 'integer', Rule::in(array_column(ScopeTypeEnum::cases(), 'value'))],
            'scope_id' => ['nullable', 'integer', 'min:1'],
            'source_type' => ['nullable', 'integer', Rule::in(array_column(ObligationSourceTypeEnum::cases(), 'value'))],
            'source_id' => ['nullable', 'integer', 'min:1'],
            'counterparty_user_id' => ['nullable', 'integer', 'min:1'],
            'limit' => ['nullable', 'integer', 'min:1', 'max:200'],
        ]);

        $userId = (int) $request->user()->getKey();
        $type = UserBalanceTypeEnum::from((string) $validated['type']);

        return response()->json([
            'data' => $this->action->execute(
                userId: $userId,
                type: $type,
                filters: $validated
            ),
        ]);
    }
}
