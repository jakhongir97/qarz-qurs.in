<?php

declare(strict_types=1);

namespace Tests\Feature\Auth;

use App\Domain\Users\Enums\UserStatusEnum;
use App\Domain\Users\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

final class ActiveApiUserTest extends TestCase
{
    use RefreshDatabase;

    public function test_inactive_user_is_signed_out_and_existing_tokens_are_revoked(): void
    {
        $user = User::factory()->create(['status' => UserStatusEnum::BLOCKED]);
        $user->createToken('existing-session');
        Sanctum::actingAs($user);

        $this->getJson('/api/me')
            ->assertUnauthorized()
            ->assertJsonPath('code', 'auth.user_inactive');

        $this->assertCount(0, $user->tokens()->get());
    }

    public function test_authenticated_api_limit_is_enforced_per_user(): void
    {
        config()->set('api.authenticated_requests_per_minute', 2);
        $user = User::factory()->create(['status' => UserStatusEnum::ACTIVE]);
        Sanctum::actingAs($user);

        $this->getJson('/api/me')->assertOk();
        $this->getJson('/api/me')->assertOk();
        $this->getJson('/api/me')
            ->assertTooManyRequests()
            ->assertJsonPath('code', 'request.rate_limited');
    }

    public function test_aged_bearer_token_is_rejected_after_the_configured_expiration(): void
    {
        config()->set('sanctum.expiration', 1);
        $user = User::factory()->create(['status' => UserStatusEnum::ACTIVE]);
        $token = $user->createToken('expired-session');

        $this->withToken($token->plainTextToken)
            ->getJson('/api/me')
            ->assertOk();

        $token->accessToken->forceFill(['created_at' => now()->subMinutes(2)])->save();

        $this->withToken($token->plainTextToken)
            ->getJson('/api/me')
            ->assertUnauthorized();
    }
}
