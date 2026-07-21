<?php

declare(strict_types=1);

namespace Tests\Feature\Contacts;

use App\Domain\Contacts\Models\ContactLink;
use App\Domain\Groups\Actions\CreateGroupAction;
use App\Domain\Identity\Enums\UserIdentificationStatusEnum;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Users\Enums\UserStatusEnum;
use App\Domain\Users\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

final class FinancialCounterpartyAuthorizationTest extends TestCase
{
    use RefreshDatabase;

    public function test_pair_creation_requires_an_active_verified_synced_contact(): void
    {
        $actor = User::factory()->create();
        $target = $this->verifiedUser('998902222222');
        Sanctum::actingAs($actor);

        $this->postJson("/api/pairs/with/{$target->id}")
            ->assertForbidden()
            ->assertJsonPath('code', 'financial_counterparty.not_authorized');

        $this->link($actor, $target);
        $this->postJson("/api/pairs/with/{$target->id}")
            ->assertOk();

        $this->assertDatabaseHas('pairs', [
            'user_min_id' => min($actor->id, $target->id),
            'user_max_id' => max($actor->id, $target->id),
        ]);

        foreach ([
            $this->verifiedUser('998903333333', UserStatusEnum::BLOCKED),
            User::factory()->create(['phone' => '998904444444']),
        ] as $ineligibleTarget) {
            $this->link($actor, $ineligibleTarget);
            $this->link($ineligibleTarget, $actor);

            $this->postJson("/api/pairs/with/{$ineligibleTarget->id}")
                ->assertForbidden()
                ->assertJsonPath('code', 'financial_counterparty.not_authorized');
        }
    }

    public function test_existing_pair_is_returned_without_reauthorizing_creation(): void
    {
        $actor = User::factory()->create();
        $target = User::factory()->create();
        Pair::query()->create([
            'user_min_id' => min($actor->id, $target->id),
            'user_max_id' => max($actor->id, $target->id),
        ]);

        Sanctum::actingAs($actor);
        $this->postJson("/api/pairs/with/{$target->id}")->assertOk();
    }

    public function test_group_add_only_accepts_active_verified_reciprocal_contacts(): void
    {
        $owner = User::factory()->create();
        $eligible = $this->verifiedUser('998902222222');
        $oneWay = $this->verifiedUser('998903333333');
        $blocked = $this->verifiedUser('998904444444', UserStatusEnum::BLOCKED);
        $unverified = User::factory()->create(['phone' => '998905555555']);
        $missingId = 999999;

        $this->link($owner, $eligible);
        $this->link($eligible, $owner);
        $this->link($owner, $oneWay);
        $this->link($owner, $blocked);
        $this->link($blocked, $owner);
        $this->link($owner, $unverified);
        $this->link($unverified, $owner);

        $group = app(CreateGroupAction::class)->execute($owner->id, 'Safe group');
        Sanctum::actingAs($owner);

        $response = $this->postJson("/api/groups/{$group->id}/members", [
            'user_ids' => [$eligible->id, $oneWay->id, $blocked->id, $unverified->id, $missingId],
        ])->assertOk();

        $response->assertJsonPath('data.added.0.user_id', $eligible->id);
        $failedByUserId = collect($response->json('data.failed'))->keyBy('user_id');
        $this->assertSame('group.user_not_found', $failedByUserId->get($missingId)['code']);
        foreach ([$oneWay->id, $blocked->id, $unverified->id] as $ineligibleId) {
            $this->assertSame(
                'financial_counterparty.not_authorized',
                $failedByUserId->get($ineligibleId)['code'],
            );
        }

        $this->assertDatabaseHas('group_members', [
            'group_id' => $group->id,
            'user_id' => $eligible->id,
        ]);
        foreach ([$oneWay->id, $blocked->id, $unverified->id, $missingId] as $rejectedId) {
            $this->assertDatabaseMissing('group_members', [
                'group_id' => $group->id,
                'user_id' => $rejectedId,
            ]);
        }
    }

    private function verifiedUser(string $phone, UserStatusEnum $status = UserStatusEnum::ACTIVE): User
    {
        return User::factory()->create([
            'phone' => $phone,
            'status' => $status,
            'identification_status' => UserIdentificationStatusEnum::VERIFIED,
        ]);
    }

    private function link(User $owner, User $contact): void
    {
        ContactLink::query()->create([
            'owner_id' => $owner->id,
            'contact_user_id' => $contact->id,
            'source' => ContactLink::SOURCE_ADDRESS_BOOK,
        ]);
    }
}
