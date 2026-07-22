<?php

declare(strict_types=1);

namespace Tests\Feature\Notifications;

use App\Domain\Groups\Enums\GroupMemberRoleEnum;
use App\Domain\Groups\Enums\GroupMemberStatusEnum;
use App\Domain\Groups\Enums\GroupStatusEnum;
use App\Domain\Groups\Models\Group;
use App\Domain\Groups\Models\GroupMember;
use App\Domain\Shared\Actions\BroadcastScopeUpdateAction;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Users\Models\User;
use App\Events\ScopeUpdated;
use App\Jobs\SendScopePushNotificationJob;
use Illuminate\Contracts\Broadcasting\ShouldBroadcast;
use Illuminate\Contracts\Broadcasting\ShouldBroadcastNow;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Bus;
use Illuminate\Support\Facades\Event;
use Tests\TestCase;

final class BroadcastScopeUpdateActionTest extends TestCase
{
    use RefreshDatabase;

    public function test_scope_updates_use_the_queued_broadcast_contract(): void
    {
        $event = new ScopeUpdated(
            recipientUserId: 1,
            type: 'debt.created',
            scopeType: ScopeTypeEnum::PAIR,
            scopeId: 2,
            actorId: 1,
        );

        self::assertInstanceOf(ShouldBroadcast::class, $event);
        self::assertNotInstanceOf(ShouldBroadcastNow::class, $event);
    }

    public function test_it_skips_push_notifications_for_the_actor_but_keeps_realtime_updates(): void
    {
        config(['push.driver' => 'apns']);

        $actor = User::query()->create([
            'phone' => '998900000001',
            'first_name' => 'Actor',
            'last_name' => 'User',
        ]);
        $otherMember = User::query()->create([
            'phone' => '998900000002',
            'first_name' => 'Other',
            'last_name' => 'Member',
        ]);

        $group = Group::query()->create([
            'owner_id' => (int) $actor->id,
            'title' => 'Weekend Trip',
            'status' => GroupStatusEnum::ACTIVE,
        ]);

        GroupMember::query()->create([
            'group_id' => (int) $group->id,
            'user_id' => (int) $actor->id,
            'role' => GroupMemberRoleEnum::OWNER,
            'status' => GroupMemberStatusEnum::ACTIVE,
            'joined_at' => now(),
        ]);

        GroupMember::query()->create([
            'group_id' => (int) $group->id,
            'user_id' => (int) $otherMember->id,
            'role' => GroupMemberRoleEnum::MEMBER,
            'status' => GroupMemberStatusEnum::ACTIVE,
            'joined_at' => now(),
        ]);

        Event::fake([ScopeUpdated::class]);
        Bus::fake();

        app(BroadcastScopeUpdateAction::class)->execute(
            scopeType: ScopeTypeEnum::GROUP,
            scopeId: (int) $group->id,
            actorId: (int) $actor->id,
            type: 'expense.created',
        );

        Event::assertDispatchedTimes(ScopeUpdated::class, 2);
        Event::assertDispatched(ScopeUpdated::class, static fn (ScopeUpdated $event): bool => $event->recipientUserId === (int) $actor->id);
        Event::assertDispatched(ScopeUpdated::class, static fn (ScopeUpdated $event): bool => $event->recipientUserId === (int) $otherMember->id);

        Bus::assertDispatchedTimes(SendScopePushNotificationJob::class, 1);
        Bus::assertDispatched(
            SendScopePushNotificationJob::class,
            static fn (SendScopePushNotificationJob $job): bool => $job->recipientUserId === (int) $otherMember->id
                && $job->actorId === (int) $actor->id
        );
        Bus::assertNotDispatched(
            SendScopePushNotificationJob::class,
            static fn (SendScopePushNotificationJob $job): bool => $job->recipientUserId === (int) $actor->id
        );
    }
}
