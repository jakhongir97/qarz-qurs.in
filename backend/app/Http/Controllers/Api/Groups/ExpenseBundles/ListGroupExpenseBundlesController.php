<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Groups\ExpenseBundles;

use App\Domain\ExpenseBundles\Actions\ListGroupExpenseBundlesAction;
use App\Domain\Groups\Models\Group;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

final class ListGroupExpenseBundlesController extends Controller
{
    public function __invoke(Request $request, Group $group, ListGroupExpenseBundlesAction $action): JsonResponse
    {
        $this->authorize('view', $group);

        $userId = (int) $request->user()->getKey();

        $data = $action->execute(
            group: $group,
            userId: $userId
        );

        return response()->json(['data' => $data]);
    }
}
