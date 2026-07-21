<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Groups;

use App\Domain\Groups\Actions\ArchiveGroupAction;
use App\Domain\Groups\Models\Group;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

final class ArchiveGroupController extends Controller
{
    public function __invoke(Request $request, Group $group, ArchiveGroupAction $action): JsonResponse
    {
        $this->authorize('archive', $group);

        $updated = $action->execute($group, (int) $request->user()->id);

        return response()->json([
            'data' => [
                'id' => $updated->id,
                'status' => $updated->status,
            ],
        ]);
    }
}
