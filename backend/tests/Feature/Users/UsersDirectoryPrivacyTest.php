<?php

declare(strict_types=1);

namespace Tests\Feature\Users;

use App\Domain\Contacts\Models\ContactLink;
use App\Domain\Identity\Enums\UserIdentificationStatusEnum;
use App\Domain\Users\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

final class UsersDirectoryPrivacyTest extends TestCase
{
    use RefreshDatabase;

    public function test_users_endpoint_returns_only_active_verified_reciprocal_contacts(): void
    {
        $actor = User::factory()->create(['phone' => '998901111111']);
        $contact = User::factory()->create([
            'phone' => '998902222222',
            'identification_status' => UserIdentificationStatusEnum::VERIFIED,
        ]);
        $oneWayContact = User::factory()->create([
            'phone' => '998904444444',
            'identification_status' => UserIdentificationStatusEnum::VERIFIED,
        ]);
        $stranger = User::factory()->create(['phone' => '998903333333']);

        ContactLink::query()->create([
            'owner_id' => (int) $actor->id,
            'contact_user_id' => (int) $contact->id,
        ]);
        ContactLink::query()->create([
            'owner_id' => (int) $contact->id,
            'contact_user_id' => (int) $actor->id,
        ]);
        ContactLink::query()->create([
            'owner_id' => (int) $actor->id,
            'contact_user_id' => (int) $oneWayContact->id,
        ]);

        Sanctum::actingAs($actor);

        $this->getJson('/api/users')
            ->assertOk()
            ->assertJsonPath('total', 1)
            ->assertJsonPath('data.0.id', (int) $contact->id)
            ->assertJsonPath('data.0.phone', '998902222222')
            ->assertJsonMissing(['id' => (int) $actor->id])
            ->assertJsonMissing(['id' => (int) $stranger->id])
            ->assertJsonMissing(['id' => (int) $oneWayContact->id])
            ->assertJsonMissing(['phone' => '998903333333']);
    }
}
