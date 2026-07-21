<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\GroupMembers;

use App\Domain\Groups\Actions\ListGroupMembersAction;
use App\Domain\Groups\Models\Group;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;

final class ListGroupMembersController extends Controller
{
    public function __invoke(Group $group, ListGroupMembersAction $action): JsonResponse
    {
        $this->authorize('view', $group);

        $members = $action->execute($group);

        return response()->json([
            'data' => $members->map(static fn ($m) => [
                'user_id' => $m->user_id,
                'full_name' => $m->user?->full_name ?? '',
                'role' => $m->role,
                'status' => $m->status,
                'joined_at' => $m->joined_at,
            ])->values(),
        ]);
    }
}
