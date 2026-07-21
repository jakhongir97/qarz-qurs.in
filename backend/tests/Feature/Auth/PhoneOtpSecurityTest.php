<?php

declare(strict_types=1);

namespace Tests\Feature\Auth;

use App\Domain\Auth\Models\PhoneOtpChallenge;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Http;
use Tests\TestCase;

final class PhoneOtpSecurityTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();

        config()->set('auth_otp.fixed_code', '111111');
        config()->set('auth_otp.fixed_code_phones', [
            '998901234567',
            '998909876543',
        ]);
        config()->set('auth_otp.rate_limits.request.ip_per_minute', 100);
        config()->set('auth_otp.rate_limits.request.phone_per_hour', 100);
        config()->set('auth_otp.rate_limits.verify.ip_per_minute', 100);
        config()->set('auth_otp.rate_limits.verify.phone_per_minute', 100);

        Cache::flush();
    }

    public function test_request_cooldown_is_shared_by_both_route_aliases_and_normalized_phone(): void
    {
        $this->postJson('/api/auth/phone/otp', [
            'phone' => '+998 90 123 45 67',
        ])->assertCreated();

        $this->postJson('/api/auth/request-otp', [
            'phone' => '998901234567',
        ])->assertStatus(429)
            ->assertJsonPath('code', 'auth.otp_cooldown');

        $this->assertDatabaseCount('phone_otp_challenges', 1);
    }

    public function test_request_ip_limit_ignores_spoofed_forwarded_ip_by_default(): void
    {
        config()->set('auth_otp.rate_limits.request.ip_per_minute', 1);

        $this->withHeaders(['X-Forwarded-For' => '192.0.2.10'])
            ->postJson('/api/auth/request-otp', [
                'phone' => '998901234567',
            ])->assertCreated();

        $this->withHeaders(['X-Forwarded-For' => '192.0.2.11'])
            ->postJson('/api/auth/phone/otp', [
                'phone' => '998909876543',
            ])->assertStatus(429)
            ->assertJsonPath('code', 'auth.otp_rate_limited');
    }

    public function test_request_routes_share_the_normalized_phone_rate_limit(): void
    {
        config()->set('auth_otp.rate_limits.request.phone_per_hour', 1);

        $this->postJson('/api/auth/request-otp', [
            'phone' => '+998 90 123 45 67',
        ])->assertCreated();

        $this->postJson('/api/auth/phone/otp', [
            'phone' => '998901234567',
        ])->assertStatus(429)
            ->assertJsonPath('code', 'auth.otp_rate_limited');
    }

    public function test_random_otp_is_sent_through_the_configured_delivery_webhook(): void
    {
        config()->set('auth_otp.delivery.url', 'https://sms.example.test/otp');
        config()->set('auth_otp.delivery.token', 'delivery-secret');
        Http::fake(['https://sms.example.test/otp' => Http::response([], 202)]);

        $this->postJson('/api/auth/request-otp', [
            'phone' => '+998 91 123 45 67',
        ])->assertCreated();

        $challenge = PhoneOtpChallenge::query()->sole();
        Http::assertSent(function ($request) use ($challenge): bool {
            $code = (string) $request['code'];

            return $request->url() === 'https://sms.example.test/otp'
                && $request->hasHeader('Authorization', 'Bearer delivery-secret')
                && $request['phone'] === '998911234567'
                && preg_match('/^\d{6}$/', $code) === 1
                && Hash::check($code, $challenge->otp_hash);
        });
    }

    public function test_failed_otp_delivery_expires_the_challenge_and_returns_service_unavailable(): void
    {
        config()->set('auth_otp.delivery.url', 'https://sms.example.test/otp');
        Http::fake(['https://sms.example.test/otp' => Http::response([], 500)]);

        $this->postJson('/api/auth/request-otp', [
            'phone' => '998911234567',
        ])->assertStatus(503)
            ->assertJsonPath('code', 'auth.otp_delivery_failed');

        $this->assertTrue(PhoneOtpChallenge::query()->sole()->expires_at->isPast());
    }

    public function test_exhausted_challenge_persists_attempts_and_rejects_the_correct_code(): void
    {
        config()->set('auth_otp.max_attempts', 3);

        $this->postJson('/api/auth/request-otp', [
            'phone' => '998901234567',
        ])->assertCreated();

        for ($attempt = 1; $attempt < 3; $attempt++) {
            $this->postJson('/api/auth/verify-otp', [
                'phone' => '998901234567',
                'code' => '000000',
            ])->assertStatus(422)
                ->assertJsonPath('code', 'auth.otp_invalid');
        }

        $this->postJson('/api/auth/verify-otp', [
            'phone' => '998901234567',
            'code' => '000000',
        ])->assertStatus(429)
            ->assertJsonPath('code', 'auth.otp_attempts_exhausted');

        $challenge = PhoneOtpChallenge::query()->sole();
        $this->assertSame(3, $challenge->attempts);
        $this->assertTrue($challenge->expires_at->isPast());

        $this->postJson('/api/auth/phone/verify', [
            'phone' => '998901234567',
            'otp' => '111111',
        ])->assertStatus(429)
            ->assertJsonPath('code', 'auth.otp_attempts_exhausted');
    }

    public function test_verify_routes_share_the_per_ip_rate_limit(): void
    {
        config()->set('auth_otp.rate_limits.verify.ip_per_minute', 1);

        foreach (['998901234567', '998909876543'] as $phone) {
            $this->postJson('/api/auth/request-otp', [
                'phone' => $phone,
            ])->assertCreated();
        }

        $this->postJson('/api/auth/verify-otp', [
            'phone' => '998901234567',
            'code' => '000000',
        ])->assertStatus(422);

        $this->postJson('/api/auth/phone/verify', [
            'phone' => '998909876543',
            'otp' => '000000',
        ])->assertStatus(429)
            ->assertJsonPath('code', 'auth.otp_rate_limited');
    }

    public function test_verify_routes_share_the_normalized_phone_rate_limit(): void
    {
        config()->set('auth_otp.rate_limits.verify.phone_per_minute', 1);

        $this->postJson('/api/auth/request-otp', [
            'phone' => '998901234567',
        ])->assertCreated();

        $this->postJson('/api/auth/verify-otp', [
            'phone' => '+998 90 123 45 67',
            'code' => '000000',
        ])->assertStatus(422);

        $this->postJson('/api/auth/phone/verify', [
            'phone' => '998901234567',
            'otp' => '000000',
        ])->assertStatus(429)
            ->assertJsonPath('code', 'auth.otp_rate_limited');
    }
}
