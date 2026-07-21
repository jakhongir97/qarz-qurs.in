<?php

declare(strict_types=1);

namespace Tests\Feature\Contacts;

use App\Domain\Contacts\Models\ContactLink;
use App\Domain\Identity\Enums\UserIdentificationStatusEnum;
use App\Domain\Users\Enums\UserStatusEnum;
use App\Domain\Users\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

final class ContactSyncSafetyTest extends TestCase
{
    use RefreshDatabase;

    public function test_sync_replaces_only_address_book_links_and_never_downgrades_invites(): void
    {
        $owner = User::factory()->create(['phone' => '998901111111']);
        $matched = User::factory()->create([
            'phone' => '998902222222',
            'identification_status' => UserIdentificationStatusEnum::VERIFIED,
        ]);
        $stale = User::factory()->create(['phone' => '998903333333']);
        $invited = User::factory()->create(['phone' => '998904444444']);

        ContactLink::query()->create([
            'owner_id' => $owner->id,
            'contact_user_id' => $stale->id,
            'source' => ContactLink::SOURCE_ADDRESS_BOOK,
        ]);
        ContactLink::query()->create([
            'owner_id' => $owner->id,
            'contact_user_id' => $invited->id,
            'source' => ContactLink::SOURCE_INVITE,
        ]);

        Sanctum::actingAs($owner);
        $this->postJson('/api/contacts/sync', [
            'phones' => ["+998\u{00A0}(90) 222-22-22", $invited->phone],
        ])->assertOk();

        $this->assertDatabaseHas('contact_links', [
            'owner_id' => $owner->id,
            'contact_user_id' => $matched->id,
            'source' => ContactLink::SOURCE_ADDRESS_BOOK,
        ]);
        $this->assertDatabaseMissing('contact_links', [
            'owner_id' => $owner->id,
            'contact_user_id' => $stale->id,
        ]);
        $this->assertDatabaseHas('contact_links', [
            'owner_id' => $owner->id,
            'contact_user_id' => $invited->id,
            'source' => ContactLink::SOURCE_INVITE,
        ]);

        $this->postJson('/api/contacts/sync', ['phones' => []])->assertOk();

        $this->assertDatabaseMissing('contact_links', [
            'owner_id' => $owner->id,
            'source' => ContactLink::SOURCE_ADDRESS_BOOK,
        ]);
        $this->assertDatabaseHas('contact_links', [
            'owner_id' => $owner->id,
            'contact_user_id' => $invited->id,
            'source' => ContactLink::SOURCE_INVITE,
        ]);
    }

    public function test_sync_rejects_invalid_or_oversized_payloads_without_mutating_links(): void
    {
        $owner = User::factory()->create(['phone' => '998901111111']);
        $contact = User::factory()->create(['phone' => '998902222222']);
        ContactLink::query()->create([
            'owner_id' => $owner->id,
            'contact_user_id' => $contact->id,
            'source' => ContactLink::SOURCE_ADDRESS_BOOK,
        ]);

        Sanctum::actingAs($owner);
        $this->postJson('/api/contacts/sync', [
            'phones' => ['call-me-at-998902222222'],
        ])->assertUnprocessable();

        $this->postJson('/api/contacts/sync', [
            'phones' => array_fill(0, 501, '998902222222'),
        ])->assertUnprocessable();

        $this->assertDatabaseHas('contact_links', [
            'owner_id' => $owner->id,
            'contact_user_id' => $contact->id,
            'source' => ContactLink::SOURCE_ADDRESS_BOOK,
        ]);
    }

    public function test_sync_route_has_an_isolated_throttle_bucket(): void
    {
        $owner = User::factory()->create();
        Sanctum::actingAs($owner);

        $this->postJson('/api/contacts/invite', [
            'phone' => '998909999999',
        ])->assertOk();

        foreach (range(1, 2) as $_) {
            $this->postJson('/api/contacts/sync', ['phones' => []])->assertOk();
        }

        $this->postJson('/api/contacts/sync', ['phones' => []])
            ->assertStatus(429);
    }

    public function test_contact_list_returns_one_way_matches_but_hides_inactive_and_unverified_accounts(): void
    {
        $owner = User::factory()->create();
        $verified = User::factory()->create([
            'identification_status' => UserIdentificationStatusEnum::VERIFIED,
        ]);
        $oneWayVerified = User::factory()->create([
            'identification_status' => UserIdentificationStatusEnum::VERIFIED,
        ]);
        $blocked = User::factory()->create([
            'status' => UserStatusEnum::BLOCKED,
            'identification_status' => UserIdentificationStatusEnum::VERIFIED,
        ]);
        $unverified = User::factory()->create();

        foreach ([$verified, $oneWayVerified, $blocked, $unverified] as $contact) {
            ContactLink::query()->create([
                'owner_id' => $owner->id,
                'contact_user_id' => $contact->id,
                'source' => ContactLink::SOURCE_ADDRESS_BOOK,
            ]);
        }
        ContactLink::query()->create([
            'owner_id' => $verified->id,
            'contact_user_id' => $owner->id,
            'source' => ContactLink::SOURCE_ADDRESS_BOOK,
        ]);

        Sanctum::actingAs($owner);
        $this->getJson('/api/contacts')
            ->assertOk()
            ->assertJsonPath('total', 2)
            ->assertJsonCount(2, 'data')
            ->assertJsonFragment(['id' => $verified->id])
            ->assertJsonFragment(['id' => $oneWayVerified->id])
            ->assertJsonMissing(['id' => $blocked->id])
            ->assertJsonMissing(['id' => $unverified->id]);
    }
}
