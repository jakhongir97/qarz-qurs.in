<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Pairs\Expenses;

use App\Domain\Expenses\Actions\Core\ListExpensePaymentsCoreAction;
use App\Domain\Expenses\Models\Expense;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

final class ListPairExpensePaymentsController extends Controller
{
    public function __construct(
        private readonly ListExpensePaymentsCoreAction $core,
    ) {
    }

    public function __invoke(Request $request, Pair $pair, Expense $expense): JsonResponse
    {
        $actorId = (int) $request->user()->id;

        if (! $pair->hasUser($actorId)) {
            throw new DomainException(
                message: 'You are not a member of this pair.',
                status: 403,
                codeKey: 'pair.not_member'
            );
        }

        $payments = $this->core->execute(
            scopeType: ScopeTypeEnum::PAIR,
            scopeId: (int) $pair->id,
            expense: $expense,
        );

        return response()->json([
            'data' => $payments,
        ]);
    }
}
