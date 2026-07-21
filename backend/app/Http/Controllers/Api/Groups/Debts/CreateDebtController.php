<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Groups\Debts;

use App\Domain\Debts\Actions\Groups\CreateDebtAction;
use App\Domain\Groups\Models\Group;
use App\Http\Controllers\Controller;
use App\Http\Requests\Api\Debts\CreateDebtRequest;
use Illuminate\Http\JsonResponse;

final class CreateDebtController extends Controller
{
    public function __invoke(CreateDebtRequest $request, Group $group, CreateDebtAction $action): JsonResponse
    {
        $this->authorize('view', $group);

        $result = $action->execute(
            group: $group,
            actorId: (int) $request->user()->getKey(),
            data: $request->validated(),
        );

        return response()->json(['data' => $result], 201);
    }
}
