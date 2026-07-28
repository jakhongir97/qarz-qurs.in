<?php

declare(strict_types=1);

namespace App\Domain\Users\Actions;

use App\Domain\Groups\Enums\GroupMemberRoleEnum;
use App\Domain\Groups\Enums\GroupMemberStatusEnum;
use App\Domain\Groups\Models\GroupMember;
use App\Domain\Users\Exceptions\UserOwnsActiveGroupException;
use App\Domain\Users\Models\User;
use Illuminate\Support\Facades\DB;
use Throwable;

final class DeleteAccountAction
{
    public function __construct(
        private readonly FinancialExitGuardAction $financialExitGuard,
    ) {
    }

    /**
     * @param User $user
     * @return void
     * @throws Throwable
     */
    public function execute(User $user): void
    {
        DB::transaction(function () use ($user) {

            $this->financialExitGuard->assertUserCanDeleteAccount((int) $user->getKey());
            $this->assertDoesNotOwnActiveGroups($user);

            // Close memberships once financial and ownership constraints are clear.
            GroupMember::query()
                ->where('user_id', $user->getKey())
                ->whereNull('left_at')
                ->update([
                    'status' => GroupMemberStatusEnum::LEFT,
                    'left_at' => now(),
                ]);

            // The DELETE revokes authentication before iOS can unregister its APNs
            // token, so deactivate every device while this transaction still owns
            // the account.
            $user->devices()->update([
                'is_active' => false,
                'last_seen_at' => now(),
            ]);

            // Logout from all devices.
            $user->tokens()->delete();

            // Anonymize personal data and mark the account closed while keeping ledger identity.
            $user->anonymize();
        });
    }

    /**
     * Best practice:
     * - If the user is OWNER of a group that has other active members, block deletion.
     * - If the user is the only active member (solo group), do NOT block deletion.
     * Active membership is determined by `left_at` being null.
     *
     * @param User $user
     * @return bool
     */
    private function ownsActiveGroups(User $user): bool
    {
        $ownedGroupIds = GroupMember::query()
            ->where('user_id', $user->getKey())
            ->where('role', GroupMemberRoleEnum::OWNER)
            ->whereNull('left_at')
            ->pluck('group_id');

        if ($ownedGroupIds->isEmpty()) {
            return false;
        }

        // Block if any owned group has more than 1 active member.
        return GroupMember::query()
            ->whereIn('group_id', $ownedGroupIds)
            ->whereNull('left_at')
            ->groupBy('group_id')
            ->havingRaw('COUNT(*) > 1')
            ->exists();
    }

    private function assertDoesNotOwnActiveGroups(User $user): void
    {
        if ($this->ownsActiveGroups($user)) {
            throw new UserOwnsActiveGroupException();
        }
    }
}
