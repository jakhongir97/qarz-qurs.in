<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\GroupMembers;

use App\Domain\Groups\Actions\AddGroupMemberAction;
use App\Domain\Groups\Models\Group;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Throwable;

final class AddGroupMemberController extends Controller
{
    /**
     * @param Request $request
     * @param Group $group
     * @param AddGroupMemberAction $action
     * @return JsonResponse
     * @throws Throwable
     */
    public function __invoke(Request $request, Group $group, AddGroupMemberAction $action): JsonResponse
    {
        $this->authorize('archive', $group);

        $data = $request->validate([
            'user_ids' => ['required', 'array', 'min:1'],
            'user_ids.*' => ['required', 'integer', 'distinct'],
        ]);

        /** @var int[] $userIds */
        $userIds = array_values(array_map('intval', $data['user_ids']));

        $result = $action->execute(
            group: $group,
            actorId: (int) $request->user()->id,
            userIds: $userIds,
        );

        return response()->json([
            'data' => $result,
        ], 200);
    }
}
