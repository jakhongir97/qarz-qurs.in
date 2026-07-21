<?php

declare(strict_types=1);

namespace App\Http\Middleware;

use App\Domain\Groups\Enums\GroupStatusEnum;
use App\Domain\Groups\Models\Group;
use Closure;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Symfony\Component\HttpFoundation\Response;

final class EnsureActiveGroup
{
    /**
     * @param  Closure(Request): Response  $next
     */
    public function handle(Request $request, Closure $next): Response
    {
        $routeGroup = $request->route('group');
        if ($routeGroup === null) {
            if ($request->input('scope_type') !== 'group') {
                return $next($request);
            }

            $inputGroupId = filter_var(
                $request->input('scope_id'),
                FILTER_VALIDATE_INT,
                ['options' => ['min_range' => 1]],
            );
            if ($inputGroupId === false) {
                return $next($request);
            }

            $groupId = $inputGroupId;
        } else {
            $groupId = $routeGroup instanceof Group ? (int) $routeGroup->id : (int) $routeGroup;
        }

        return DB::transaction(static function () use ($request, $next, $groupId): Response {
            $group = Group::query()->lockForUpdate()->findOrFail($groupId);

            if ($group->status !== GroupStatusEnum::ACTIVE) {
                return new JsonResponse([
                    'message' => 'Archived groups are read-only.',
                    'code' => 'group.archived_read_only',
                ], 409);
            }

            if ($request->route('group') !== null) {
                $request->route()?->setParameter('group', $group);
            }

            return $next($request);
        });
    }
}
