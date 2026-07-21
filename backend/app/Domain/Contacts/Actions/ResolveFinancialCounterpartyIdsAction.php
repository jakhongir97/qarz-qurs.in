<?php

declare(strict_types=1);

namespace App\Domain\Contacts\Actions;

use App\Domain\Contacts\Models\ContactLink;
use App\Domain\Identity\Enums\UserIdentificationStatusEnum;
use App\Domain\Users\Enums\UserStatusEnum;
use App\Domain\Users\Models\User;

final class ResolveFinancialCounterpartyIdsAction
{
    /**
     * Return active, verified targets that are known contacts of the actor.
     * Callers keep this lookup and the resulting mutation in one database transaction.
     *
     * @param int[] $targetIds
     *
     * @return int[]
     */
    public function execute(int $actorId, array $targetIds, bool $requireReciprocal = true): array
    {
        $targetIds = array_values(array_unique(array_filter(
            array_map('intval', $targetIds),
            static fn (int $id): bool => $id > 0 && $id !== $actorId,
        )));

        if ($targetIds === []) {
            return [];
        }

        $lockIds = array_values(array_unique([...$targetIds, $actorId]));
        sort($lockIds, SORT_NUMERIC);

        $eligibleTargetIds = User::withTrashed()
            ->whereIn('id', $lockIds)
            ->orderBy('id')
            ->lockForUpdate()
            ->get(['id', 'status', 'identification_status', 'deleted_at'])
            ->filter(static fn (User $user): bool => in_array((int) $user->id, $targetIds, true)
                && $user->deleted_at === null
                && $user->status === UserStatusEnum::ACTIVE
                && $user->identification_status === UserIdentificationStatusEnum::VERIFIED)
            ->pluck('id')
            ->map(static fn ($id): int => (int) $id)
            ->all();

        if ($eligibleTargetIds === []) {
            return [];
        }

        $outboundIds = ContactLink::query()
            ->where('owner_id', $actorId)
            ->whereIn('contact_user_id', $eligibleTargetIds)
            ->pluck('contact_user_id')
            ->map(static fn ($id): int => (int) $id)
            ->all();

        if ($outboundIds === []) {
            return [];
        }

        if (! $requireReciprocal) {
            return array_values(array_intersect($targetIds, $outboundIds));
        }

        $reciprocalIds = ContactLink::query()
            ->whereIn('owner_id', $outboundIds)
            ->where('contact_user_id', $actorId)
            ->pluck('owner_id')
            ->map(static fn ($id): int => (int) $id)
            ->all();

        return array_values(array_intersect($targetIds, $reciprocalIds));
    }
}
