<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Groups\Debts;

use App\Domain\Debts\Actions\Groups\DeleteDebtAction;
use App\Domain\Debts\Models\Debt;
use App\Domain\Groups\Models\Group;
use App\Http\Controllers\Controller;
use Illuminate\Http\Response;
use Illuminate\Http\Request;
use Throwable;

final class DeleteDebtController extends Controller
{
    /**
     * @throws Throwable
     */
    public function __invoke(Request $request, Group $group, Debt $debt, DeleteDebtAction $action): Response
    {
        $this->authorize('view', $group);

        $action->execute(
            group: $group,
            debt: $debt,
            actorId: (int) $request->user()->getKey(),
        );

        return response()->noContent();
    }
}
