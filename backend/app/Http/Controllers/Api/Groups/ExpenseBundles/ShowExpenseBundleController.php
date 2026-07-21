<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Groups\ExpenseBundles;

use App\Domain\ExpenseBundles\Actions\ShowExpenseBundleAction;
use App\Domain\ExpenseBundles\Models\ExpenseBundle;
use App\Domain\Groups\Models\Group;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

final class ShowExpenseBundleController extends Controller
{
    public function __invoke(
        Request $request,
        Group $group,
        ExpenseBundle $bundle,
        ShowExpenseBundleAction $action
    ): JsonResponse
    {
        $this->authorize('view', $group);

        $userId = (int)$request->user()->getKey();

        $data = $action->execute(
            group: $group,
            bundle: $bundle,
            userId: $userId
        );

        return response()->json(['data' => $data]);
    }
}
