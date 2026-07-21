<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Groups;

use App\Domain\Groups\Actions\ShowGroupAction;
use App\Domain\Groups\Models\Group;
use App\Domain\Shared\Support\Money;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;

final class ShowGroupController extends Controller
{
    public function __invoke(Group $group, ShowGroupAction $action): JsonResponse
    {
        $this->authorize('view', $group);

        $result = $action->execute($group, (int) auth()->id());
        /** @var Group $group */
        $group = $result['group'];
        $balancesCurrencyCode = (string) ($result['balances_currency_code'] ?? config('currency.default_code', 'UZS'));
        $currentUserOwes = (int) ($result['current_user_owes_sum_minor'] ?? 0);
        $currentUserTakes = (int) ($result['current_user_takes_sum_minor'] ?? 0);

        return response()->json([
            'data' => [
                'id' => $group->id,
                'title' => $group->title,
                'description' => $group->description,
                'status' => $group->status,
                'owner_id' => $group->owner_id,
                'created_at' => $group->created_at,
                'current_user_obligations' => [
                    'currency_code' => $balancesCurrencyCode,
                    'owes' => Money::fromMinor($currentUserOwes),
                    'takes' => Money::fromMinor($currentUserTakes),
                    'owes_by_currency' => (array) ($result['current_user_owes_by_currency'] ?? []),
                    'takes_by_currency' => (array) ($result['current_user_takes_by_currency'] ?? []),
                ],
                'members' => $group->members->map(static fn ($m) => [
                    'user_id' => $m->user_id,
                    'full_name' => $m->user?->full_name,
                    'role' => $m->role,
                    'status' => $m->status,
                    'joined_at' => $m->joined_at,
                ])->values(),
            ],
        ]);
    }
}
