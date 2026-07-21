<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Groups;

use App\Domain\Groups\Actions\LeaveGroupAction;
use App\Domain\Groups\Models\Group;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Throwable;

final class LeaveGroupController extends Controller
{
    /**
     * @param Request $request
     * @param Group $group
     * @param LeaveGroupAction $action
     * @return JsonResponse
     * @throws Throwable
     */
    public function __invoke(Request $request, Group $group, LeaveGroupAction $action): JsonResponse
    {
        $this->authorize('leave', $group);

        $action->execute($group, (int) $request->user()->id);

        return response()->json([
            'message' => 'Success. You`ve just left the group.',
        ]);
    }
}
