<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Groups\ExpenseBundles;

use App\Domain\ExpenseBundles\Models\ExpenseBundle;
use App\Domain\Groups\Models\Group;
use App\Domain\Obligations\Enums\ObligationSourceTypeEnum;
use App\Domain\Obligations\Models\Obligation;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Support\Money;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Symfony\Component\HttpFoundation\Response;

final class ListExpenseBundleObligationsController extends Controller
{
    public function __invoke(Group $group, ExpenseBundle $bundle): JsonResponse
    {
        $this->authorize('view', $group);

        // Safety check (even with scopeBindings)
        if ($bundle->group_id !== $group->id) {
            abort(404);
        }

        $obligations = Obligation::query()
            ->where('scope_type', ScopeTypeEnum::GROUP->value)
            ->where('scope_id', (int) $group->id)
            ->where('source_type', ObligationSourceTypeEnum::EXPENSE_BUNDLE)
            ->where('source_id', (int) $bundle->id)
            ->orderBy('id')
            ->get();

        return response()->json([
            'data' => $obligations->map(fn (Obligation $o) => [
                'id' => $o->id,
                'from_user_id' => $o->debtor_id,
                'to_user_id' => $o->creditor_id,
                'currency_code' => $o->currency_code->value,
                'amount' => Money::fromMinor((int) $o->amount),
                'status' => $o->status->value,
                'settled_at' => $o->settled_at?->toIso8601String(),
            ]),
        ], Response::HTTP_OK);
    }
}
