<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Groups\ExpenseBundles;

use App\Domain\ExpenseBundles\Actions\CreateExpenseBundleAction;
use App\Domain\Groups\Models\Group;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Throwable;

final class CreateExpenseBundleController extends Controller
{
    public function __construct(
        private readonly CreateExpenseBundleAction $action,
    ) {
    }

    /**
     * @throws Throwable
     */
    public function __invoke(Request $request, Group $group): JsonResponse
    {
        $this->authorize('createExpenseBundle', $group);

        $userId = (int) $request->user()->getKey();

        $data = $request->validate([
            'title' => ['required', 'string', 'max:255'],
            'note' => ['nullable', 'string'],
        ]);

        $result = $this->action->execute(
            group: $group,
            userId: $userId,
            title: (string) $data['title'],
            note: $data['note'] ?? null,
        );

        return response()->json(['data' => $result], 201);
    }
}
