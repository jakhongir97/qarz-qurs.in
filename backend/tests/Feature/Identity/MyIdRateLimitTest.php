<?php

declare(strict_types=1);

namespace Tests\Feature\Identity;

use App\Domain\Identity\Enums\UserIdentityVerificationStatusEnum;
use App\Domain\Identity\Models\UserIdentityVerification;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Str;
use Tests\TestCase;

final class MyIdRateLimitTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();

        config()->set('identity.rate_limits.session.ip_per_minute', 100);
        config()->set('identity.rate_limits.session.phone_per_hour', 100);
        config()->set('identity.rate_limits.complete.ip_per_minute', 100);
        config()->set('identity.rate_limits.complete.verification_per_minute', 100);

        Cache::flush();
    }

    public function test_myid_session_ip_limit_ignores_spoofed_forwarded_ip_by_default(): void
    {
        config()->set('identity.rate_limits.session.ip_per_minute', 1);

        $this->withHeaders(['X-Forwarded-For' => '192.0.2.30'])
            ->postJson('/api/auth/myid/session', [
                'phone_number' => '998901234567',
            ])->assertUnprocessable();

        $this->withHeaders(['X-Forwarded-For' => '192.0.2.31'])
            ->postJson('/api/auth/myid/session', [
                'phone_number' => '998909876543',
            ])->assertStatus(429)
            ->assertExactJson($this->genericRateLimitError());
    }

    public function test_myid_session_is_limited_by_normalized_phone_across_ips(): void
    {
        config()->set('identity.rate_limits.session.phone_per_hour', 1);

        $this->withServerVariables(['REMOTE_ADDR' => '192.0.2.10'])
            ->postJson('/api/auth/myid/session', [
                'phone_number' => '+998 90 123 45 67',
            ])->assertUnprocessable();

        $this->withServerVariables(['REMOTE_ADDR' => '192.0.2.11'])
            ->postJson('/api/auth/myid/session', [
                'phone_number' => '998901234567',
            ])->assertStatus(429)
            ->assertExactJson($this->genericRateLimitError());
    }

    public function test_myid_completion_is_limited_by_ip_across_verifications(): void
    {
        config()->set('identity.rate_limits.complete.ip_per_minute', 1);
        $first = $this->verification();
        $second = $this->verification();

        $this->postJson('/api/auth/myid/verifications/'.$first->external_id.'/complete')
            ->assertUnprocessable();

        $this->postJson('/api/auth/myid/verifications/'.$second->external_id.'/complete')
            ->assertStatus(429)
            ->assertExactJson($this->genericRateLimitError());
    }

    public function test_myid_completion_is_limited_by_verification_across_ips(): void
    {
        config()->set('identity.rate_limits.complete.verification_per_minute', 1);
        $verification = $this->verification();
        $url = '/api/auth/myid/verifications/'.$verification->external_id.'/complete';

        $this->withServerVariables(['REMOTE_ADDR' => '192.0.2.20'])
            ->postJson($url)
            ->assertUnprocessable();

        $this->withServerVariables(['REMOTE_ADDR' => '192.0.2.21'])
            ->postJson($url)
            ->assertStatus(429)
            ->assertExactJson($this->genericRateLimitError());
    }

    private function verification(): UserIdentityVerification
    {
        return UserIdentityVerification::query()->create([
            'provider' => 'myid',
            'status' => UserIdentityVerificationStatusEnum::PENDING,
            'external_id' => (string) Str::uuid(),
            'requested_at' => now(),
        ]);
    }

    /** @return array{message:string,code:string} */
    private function genericRateLimitError(): array
    {
        return [
            'message' => 'Too many requests.',
            'code' => 'request.rate_limited',
        ];
    }
}
