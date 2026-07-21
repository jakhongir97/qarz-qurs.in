<?php

declare(strict_types=1);

namespace App\Domain\Shared\Actions;

use App\Domain\Groups\Enums\GroupMemberStatusEnum;
use App\Domain\Groups\Models\GroupMember;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Shared\Enums\ScopeTypeEnum;

final class ResolveScopeRecipientUserIdsAction
{
    /**
     * @return int[]
     */
    public function execute(ScopeTypeEnum $scopeType, int $scopeId): array
    {
        if ($scopeType === ScopeTypeEnum::GROUP) {
            return GroupMember::query()
                ->where('group_id', $scopeId)
                ->where('status', GroupMemberStatusEnum::ACTIVE)
                ->whereNull('left_at')
                ->pluck('user_id')
                ->map(static fn (mixed $id): int => (int) $id)
                ->filter(static fn (int $id): bool => $id > 0)
                ->unique()
                ->values()
                ->all();
        }

        /** @var Pair|null $pair */
        $pair = Pair::query()
            ->whereKey($scopeId)
            ->first(['id', 'user_min_id', 'user_max_id']);

        if (! $pair instanceof Pair) {
            return [];
        }

        return collect([
            (int) $pair->user_min_id,
            (int) $pair->user_max_id,
        ])
            ->filter(static fn (int $id): bool => $id > 0)
            ->unique()
            ->values()
            ->all();
    }
}
