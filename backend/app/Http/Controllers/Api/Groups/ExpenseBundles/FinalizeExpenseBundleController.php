<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Groups\ExpenseBundles;

use App\Domain\ExpenseBundles\Actions\FinalizeExpenseBundleAction;
use App\Domain\ExpenseBundles\Models\ExpenseBundle;
use App\Domain\Groups\Models\Group;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;
use Throwable;

final class FinalizeExpenseBundleController extends Controller
{
    /**
     * @throws Throwable
     */
    public function __invoke(
        Request $request,
        Group $group,
        ExpenseBundle $bundle,
        FinalizeExpenseBundleAction $action,
    ): JsonResponse {
        $this->authorize('view', $group);

        $result = $action->execute(
            group: $group,
            bundle: $bundle,
            actorId: (int) $request->user()->getKey(),
        );

        return response()->json($result, Response::HTTP_OK);
    }
}
