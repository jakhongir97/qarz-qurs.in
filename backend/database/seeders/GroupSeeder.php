<?php

declare(strict_types=1);

namespace Database\Seeders;

use App\Domain\Groups\Enums\GroupMemberRoleEnum;
use App\Domain\Groups\Enums\GroupMemberStatusEnum;
use App\Domain\Groups\Enums\GroupStatusEnum;
use App\Domain\Groups\Models\Group;
use App\Domain\Groups\Models\GroupMember;
use App\Domain\Users\Models\User;
use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\DB;

final class GroupSeeder extends Seeder
{
    /**
     * Seed groups with members.
     */
    public function run(): void
    {
        $users = User::query()->take(6)->get();

        DB::transaction(function () use ($users): void {
            /** @var Group $group */
            $group = Group::query()->create([
                'owner_id' => $users[0]->id,
                'title' => 'Trip to Samarkand',
                'description' => 'Seeded travel group',
                'status' => GroupStatusEnum::ACTIVE,
            ]);

            // Owner
            GroupMember::query()->create([
                'group_id' => $group->id,
                'user_id' => $users[0]->id,
                'role' => GroupMemberRoleEnum::OWNER,
                'status' => GroupMemberStatusEnum::ACTIVE,
                'joined_at' => now(),
            ]);

            // Members
            foreach ($users->slice(1, 5) as $user) {
                GroupMember::query()->create([
                    'group_id' => $group->id,
                    'user_id' => $user->id,
                    'role' => GroupMemberRoleEnum::MEMBER,
                    'status' => GroupMemberStatusEnum::ACTIVE,
                    'joined_at' => now(),
                ]);
            }
        });
    }
}
