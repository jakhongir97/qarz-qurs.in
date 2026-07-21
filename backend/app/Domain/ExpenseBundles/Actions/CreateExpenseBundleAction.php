<?php

declare(strict_types=1);

namespace App\Domain\ExpenseBundles\Actions;

use App\Domain\ExpenseBundles\Enums\ExpenseBundleStatusEnum;
use App\Domain\ExpenseBundles\Models\ExpenseBundle;
use App\Domain\Groups\Models\Group;
use App\Domain\Groups\Models\GroupMember;
use App\Domain\Shared\Actions\BroadcastScopeUpdateAction;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;
use Illuminate\Support\Facades\DB;
use Throwable;

final class CreateExpenseBundleAction
{
    public function __construct(
        private readonly BroadcastScopeUpdateAction $broadcastScopeUpdate,
    ) {
    }

    /**
     * Create an expense bundle (logical grouping for multiple expenses).
     *
     * Rules (MVP):
     * - Creator must be an active group member
     * - Bundle belongs to exactly one group
     *
     * @return array<string, mixed>
     * @throws Throwable
     */
    public function execute(
        Group $group,
        int $userId,
        string $title,
        ?string $note = null
    ): array {
        $isMember = GroupMember::query()
            ->where('group_id', $group->id)
            ->where('user_id', $userId)
            ->whereNull('left_at')
            ->exists();

        if (! $isMember) {
            throw new DomainException(
                message: 'You are not a member of this group.',
                status: 403,
                codeKey: 'group.not_member'
            );
        }

        return DB::transaction(function () use ($group, $userId, $title, $note): array {
            $bundle = ExpenseBundle::create([
                'group_id' => $group->id,
                'creator_id' => $userId,
                'title' => $title,
                'note' => $note,
                'status' => ExpenseBundleStatusEnum::DRAFT,
            ]);

            $this->broadcastScopeUpdate->execute(
                scopeType: ScopeTypeEnum::GROUP,
                scopeId: (int) $group->id,
                actorId: $userId,
                type: 'expense_bundle.created',
                entityType: 'expense_bundle',
                entityId: (int) $bundle->id,
                payload: [
                    'status' => (int) $bundle->status->value,
                ],
            );

            return [
                'id' => $bundle->id,
                'group_id' => $bundle->group_id,
                'creator_id' => $bundle->creator_id,
                'title' => $bundle->title,
                'note' => $bundle->note,
                'status' => $bundle->status->value,
                'created_at' => $bundle->created_at?->toIso8601String(),
            ];
        });
    }
}
