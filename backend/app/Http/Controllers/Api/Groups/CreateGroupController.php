<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Groups;

use App\Domain\Groups\Actions\CreateGroupAction;
use App\Http\Controllers\Controller;
use App\Http\Requests\Api\Groups\CreateGroupRequest;
use Illuminate\Http\JsonResponse;

final class CreateGroupController extends Controller
{
    public function __invoke(CreateGroupRequest $request, CreateGroupAction $action): JsonResponse
    {
        $user = $request->user();

        $group = $action->execute(
            ownerId: (int) $user->id,
            title: $request->string('title')->toString(),
            description: $request->input('description'),
        );

        return response()->json([
            'data' => [
                'id' => $group->id,
                'title' => $group->title,
                'description' => $group->description,
                'status' => $group->status,
                'owner_id' => $group->owner_id,
                'created_at' => $group->created_at,
            ],
        ], 201);
    }
}
