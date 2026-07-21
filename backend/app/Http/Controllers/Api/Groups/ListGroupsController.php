<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Groups;

use App\Domain\Groups\Actions\ListUserGroupsAction;
use App\Domain\Shared\Support\PaginatorResponse;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

final class ListGroupsController extends Controller
{
    public function __invoke(Request $request, ListUserGroupsAction $action): JsonResponse
    {
        $validated = $request->validate([
            'per_page' => ['sometimes', 'integer', 'min:1', 'max:100'],
        ]);

        $perPage = (int) ($validated['per_page'] ?? 20);
        $groups = $action->execute((int) $request->user()->id, $perPage);

        return response()->json(PaginatorResponse::format($groups));
    }
}
