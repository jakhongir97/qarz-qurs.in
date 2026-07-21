<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Groups\Debts;

use App\Domain\Debts\Actions\Groups\ListGroupDebtsAction;
use App\Domain\Groups\Models\Group;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

final class ListGroupDebtsController extends Controller
{
    public function __invoke(Request $request, Group $group, ListGroupDebtsAction $action): JsonResponse
    {
        $this->authorize('view', $group);

        $result = $action->execute(
            group: $group,
            actorId: (int) $request->user()->getKey(),
        );

        return response()->json(['data' => $result]);
    }
}
