<?php

declare(strict_types=1);

namespace Tests\Feature\Contacts;

use App\Domain\Contacts\Models\ContactInvite;
use App\Domain\Contacts\Models\ContactLink;
use App\Domain\Identity\Enums\UserIdentificationStatusEnum;
use App\Domain\Users\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

final class ContactInviteFlowTest extends TestCase
{
    use RefreshDatabase;

    public function test_invite_is_persisted_hashed_and_acceptance_creates_reciprocal_contact_and_pair(): void
    {
        config()->set('app.url', 'https://qarz-qurs.uz');
        $inviter = User::factory()->create(['phone' => '998901111111']);
        $invitee = User::factory()->create([
            'phone' => '998902222222',
            'identification_status' => UserIdentificationStatusEnum::VERIFIED,
        ]);

        Sanctum::actingAs($inviter);
        $inviteResponse = $this->postJson('/api/contacts/invite', [
            'phone' => '+998 90 222 22 22',
        ])->assertOk();

        $link = (string) $inviteResponse->json('invite_link');
        $token = basename((string) parse_url($link, PHP_URL_PATH));
        $this->assertMatchesRegularExpression('/^[a-f0-9]{64}$/', $token);
        $this->assertDatabaseHas('contact_invites', [
            'inviter_id' => (int) $inviter->id,
            'invited_phone' => '998902222222',
            'token_hash' => hash('sha256', $token),
            'accepted_user_id' => null,
        ]);
        $this->assertDatabaseMissing('contact_invites', ['token_hash' => $token]);

        Sanctum::actingAs($invitee);
        $accepted = $this->postJson('/api/invites/accept', ['token' => $link])
            ->assertOk()
            ->assertJsonPath('status', 'ok')
            ->assertJsonPath('inviter_id', (int) $inviter->id);

        $pairId = (int) $accepted->json('pair_id');
        $this->assertGreaterThan(0, $pairId);
        $this->assertDatabaseHas('pairs', [
            'id' => $pairId,
            'user_min_id' => min((int) $inviter->id, (int) $invitee->id),
            'user_max_id' => max((int) $inviter->id, (int) $invitee->id),
        ]);
        $this->assertDatabaseHas('contact_links', [
            'owner_id' => (int) $inviter->id,
            'contact_user_id' => (int) $invitee->id,
            'source' => ContactLink::SOURCE_INVITE,
        ]);
        $this->assertDatabaseHas('contact_links', [
            'owner_id' => (int) $invitee->id,
            'contact_user_id' => (int) $inviter->id,
            'source' => ContactLink::SOURCE_INVITE,
        ]);
        $this->assertDatabaseHas('contact_invites', [
            'token_hash' => hash('sha256', $token),
            'accepted_user_id' => (int) $invitee->id,
        ]);

        $this->postJson('/api/invites/accept', ['token' => $token])
            ->assertOk()
            ->assertJsonPath('pair_id', $pairId);

        $this->postJson('/api/contacts/sync', ['phones' => []])->assertOk();
        $this->postJson('/api/contacts/sync', ['phones' => [$inviter->phone]])->assertOk();

        Sanctum::actingAs($inviter);
        $this->postJson('/api/contacts/sync', ['phones' => []])->assertOk();

        $this->assertDatabaseHas('contact_links', [
            'owner_id' => (int) $inviter->id,
            'contact_user_id' => (int) $invitee->id,
            'source' => ContactLink::SOURCE_INVITE,
        ]);
        $this->assertDatabaseHas('contact_links', [
            'owner_id' => (int) $invitee->id,
            'contact_user_id' => (int) $inviter->id,
            'source' => ContactLink::SOURCE_INVITE,
        ]);
    }

    public function test_invite_cannot_be_accepted_by_a_different_phone(): void
    {
        $inviter = User::factory()->create(['phone' => '998901111111']);
        $invitee = User::factory()->create(['phone' => '998902222222']);
        $wrongUser = User::factory()->create(['phone' => '998903333333']);

        Sanctum::actingAs($inviter);
        $link = (string) $this->postJson('/api/contacts/invite', [
            'phone' => $invitee->phone,
        ])->assertOk()->json('invite_link');

        Sanctum::actingAs($wrongUser);
        $this->postJson('/api/invites/accept', ['token' => $link])
            ->assertForbidden()
            ->assertJsonPath('code', 'contact.invite_account_mismatch');

        $this->assertDatabaseCount('pairs', 0);
        $this->assertDatabaseCount('contact_links', 0);
    }

    public function test_expired_invite_is_rejected(): void
    {
        $inviter = User::factory()->create(['phone' => '998901111111']);
        $invitee = User::factory()->create(['phone' => '998902222222']);

        Sanctum::actingAs($inviter);
        $link = (string) $this->postJson('/api/contacts/invite', [
            'phone' => $invitee->phone,
        ])->assertOk()->json('invite_link');
        ContactInvite::query()->update(['expires_at' => now()->subMinute()]);

        Sanctum::actingAs($invitee);
        $this->postJson('/api/invites/accept', ['token' => $link])
            ->assertNotFound()
            ->assertJsonPath('code', 'contact.invite_invalid');
    }

    public function test_accept_invite_requires_authentication(): void
    {
        $this->postJson('/api/invites/accept', ['token' => str_repeat('a', 64)])
            ->assertUnauthorized();
    }

    public function test_only_expired_invites_past_retention_are_prunable(): void
    {
        config()->set('contacts.invite_retention_days', 30);
        $inviter = User::factory()->create(['phone' => '998901111111']);

        $old = ContactInvite::query()->create([
            'inviter_id' => $inviter->id,
            'invited_phone' => '998902222222',
            'token_hash' => hash('sha256', 'old'),
            'expires_at' => now()->subDays(31),
        ]);
        ContactInvite::query()->create([
            'inviter_id' => $inviter->id,
            'invited_phone' => '998903333333',
            'token_hash' => hash('sha256', 'recent'),
            'expires_at' => now()->subDays(29),
        ]);

        $this->assertSame(
            [$old->id],
            (new ContactInvite())->prunable()->pluck('id')->all(),
        );
    }
}
