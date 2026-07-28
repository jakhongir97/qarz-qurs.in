<?php

declare(strict_types=1);

namespace Tests\Feature\Identity;

use App\Domain\Identity\Contracts\IdentityVerificationGateway;
use App\Domain\Identity\Enums\UserIdentificationStatusEnum;
use App\Domain\Identity\Enums\UserIdentityVerificationStatusEnum;
use App\Domain\Identity\Models\UserIdentityVerification;
use App\Domain\Legal\Models\LegalDocumentVersion;
use App\Domain\Users\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use Illuminate\Testing\TestResponse;
use Laravel\Sanctum\Sanctum;
use Mockery;
use Tests\TestCase;

final class MyIdOnboardingTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();

        config()->set('services.myid.driver', 'myid');
        config()->set('services.myid.base_url', 'https://api.myid.uz');
        config()->set('services.myid.client_id', 'demo-client-id');
        config()->set('services.myid.client_secret', 'demo-client-secret');
        config()->set('services.myid.client_hash_id', 'demo-client-hash-id');
        config()->set('services.myid.client_hash', 'demo-client-hash');
        config()->set('services.myid.environment', 'production');
        config()->set('services.myid.timeout', 5);
        config()->set('auth_otp.fixed_code', '111111');
        config()->set('auth_otp.fixed_code_phones', [
            '998901234567',
            '998909999999',
        ]);

        Cache::flush();
    }

    public function test_mobile_can_read_current_auth_terms_before_starting_myid(): void
    {
        $this->getJson('/api/legal/required?context=auth')
            ->assertOk()
            ->assertJsonPath('data.context', 'auth')
            ->assertJsonPath('data.acceptance_required', true)
            ->assertJsonPath('data.required_documents.0.code', 'qarz_qurs_terms')
            ->assertJsonPath('data.required_documents.0.version', (string) config('legal.documents.qarz_qurs_terms.version'))
            ->assertJsonPath('data.required_documents.0.title', (string) config('legal.documents.qarz_qurs_terms.title'))
            ->assertJsonPath('data.required_documents.0.summary.0', 'I agree to the Qarz-Qurs public offer and app terms.');
    }

    public function test_myid_session_requires_current_auth_terms_acceptance(): void
    {
        Http::fakeSequence()
            ->push($this->myIdTokenPayload())
            ->push(['session_id' => 'provider-session-after-phone']);
        $phone = $this->confirmedPhonePayload();

        $this->postJson('/api/auth/myid/session', [
            'pass_data' => 'AD1234567',
            'birth_date' => '2000-02-01',
            ...$phone,
            'accepted_legal_documents' => [],
        ])->assertStatus(422)
            ->assertJsonPath('code', 'legal.acceptance_required');

        $this->postJson('/api/auth/myid/session', [
            'pass_data' => 'AD1234567',
            'birth_date' => '2000-02-01',
            ...$phone,
            'accepted_legal_documents' => [
                [
                    'code' => 'qarz_qurs_terms',
                    'version' => 'stale-version',
                ],
            ],
        ])->assertStatus(422)
            ->assertJsonPath('code', 'legal.document_version_stale');

        Http::assertNothingSent();
    }

    public function test_myid_session_accepts_matching_debug_provider_configuration(): void
    {
        config()->set('services.myid.environment', 'debug');
        config()->set('services.myid.base_url', 'https://api.devmyid.uz');
        Http::fakeSequence()
            ->push($this->myIdTokenPayload())
            ->push(['session_id' => 'debug-provider-session']);

        $this->postJson('/api/auth/myid/session', [
            'pass_data' => 'AD1234567',
            'birth_date' => '2000-02-01',
            ...$this->confirmedPhonePayload(),
            'accepted_legal_documents' => $this->acceptedAuthTermsPayload(),
        ])->assertCreated()
            ->assertJsonPath('data.sdk.session_id', 'debug-provider-session')
            ->assertJsonPath('data.sdk.environment', 'debug');

        Http::assertSent(static fn ($request): bool => str_starts_with(
            $request->url(),
            'https://api.devmyid.uz/'
        ));
    }

    public function test_myid_session_rejects_mismatched_provider_environment_and_base_url(): void
    {
        foreach ([
            ['debug', 'https://api.myid.uz', '998901234567'],
            ['production', 'https://api.devmyid.uz', '998909999999'],
        ] as [$environment, $baseUrl, $phone]) {
            config()->set('services.myid.environment', $environment);
            config()->set('services.myid.base_url', $baseUrl);

            $this->postJson('/api/auth/myid/session', [
                'pass_data' => 'AD1234567',
                'birth_date' => '2000-02-01',
                ...$this->confirmedPhonePayload($phone),
                'accepted_legal_documents' => $this->acceptedAuthTermsPayload(),
            ])->assertStatus(503)
                ->assertJsonPath('code', 'identity.myid.not_configured');
        }

        Http::assertNothingSent();
    }

    public function test_myid_session_rejects_unsupported_sdk_environment_before_persisting(): void
    {
        $gateway = Mockery::mock(IdentityVerificationGateway::class);
        $gateway->shouldReceive('createSession')->once()->andReturn([
            'session_id' => 'provider-session',
            'client_hash_id' => 'client-hash-id',
            'client_hash' => 'client-hash',
            'environment' => 'sandbox',
        ]);
        $this->app->instance(IdentityVerificationGateway::class, $gateway);

        $this->postJson('/api/auth/myid/session', [
            'pass_data' => 'AD1234567',
            'birth_date' => '2000-02-01',
            ...$this->confirmedPhonePayload(),
            'accepted_legal_documents' => $this->acceptedAuthTermsPayload(),
        ])->assertStatus(503)
            ->assertJsonPath('code', 'identity.myid.not_configured');

        $this->assertDatabaseCount('user_identity_verifications', 0);
    }

    public function test_myid_session_rejects_incomplete_sdk_payload_before_persisting(): void
    {
        $gateway = Mockery::mock(IdentityVerificationGateway::class);
        $gateway->shouldReceive('createSession')->once()->andReturn([
            'session_id' => 'provider-session',
            'client_hash_id' => '',
            'client_hash' => 'client-hash',
            'environment' => 'production',
        ]);
        $this->app->instance(IdentityVerificationGateway::class, $gateway);

        $this->postJson('/api/auth/myid/session', [
            'pass_data' => 'AD1234567',
            'birth_date' => '2000-02-01',
            ...$this->confirmedPhonePayload(),
            'accepted_legal_documents' => $this->acceptedAuthTermsPayload(),
        ])->assertStatus(502)
            ->assertJsonPath('code', 'identity.myid.invalid_session_response');

        $this->assertDatabaseCount('user_identity_verifications', 0);
    }

    public function test_phone_otp_must_be_verified_before_myid_session(): void
    {
        Http::fakeSequence()
            ->push($this->myIdTokenPayload())
            ->push(['session_id' => 'provider-session-after-phone']);

        $this->postJson('/api/auth/request-otp', [
            'phone' => '+998 90 123 45 67',
        ])->assertCreated()
            ->assertJsonPath('data.phone', '998901234567');

        $this->postJson('/api/auth/verify-otp', [
            'phone' => '+998 90 123 45 67',
            'code' => '000000',
        ])->assertStatus(422)
            ->assertJsonPath('code', 'auth.otp_invalid');

        $verified = $this->postJson('/api/auth/verify-otp', [
            'phone' => '+998 90 123 45 67',
            'code' => '111111',
        ])->assertOk()
            ->assertJsonPath('data.phone', '998901234567')
            ->assertJsonPath('data.phone_confirmed', true);

        $this->postJson('/api/auth/myid/session', [
            'pass_data' => 'AD1234567',
            'birth_date' => '2000-02-01',
            'phone_number' => '+998 90 123 45 67',
            'phone_confirmation_token' => $verified->json('data.phone_confirmation_token'),
            'accepted_legal_documents' => $this->acceptedAuthTermsPayload(),
        ])->assertCreated();
    }

    public function test_myid_session_uses_pass_data_flow(): void
    {
        Log::spy();

        Http::fakeSequence()
            ->push($this->myIdTokenPayload())
            ->push(['session_id' => 'provider-session-with-passport']);

        $response = $this->postJson('/api/auth/myid/session', [
            'pass_data' => 'AD1234567',
            'birth_date' => '2000-02-01',
            ...$this->confirmedPhonePayload(),
            'accepted_legal_documents' => $this->acceptedAuthTermsPayload(),
        ], [
            'X-Correlation-ID' => 'mobile-myid-correlation-1',
            'X-App-Version' => '1.2.3',
            'X-Platform' => 'ios',
        ]);

        $response->assertCreated()
            ->assertHeader('X-Correlation-ID', 'mobile-myid-correlation-1')
            ->assertJsonPath('data.correlation_id', 'mobile-myid-correlation-1')
            ->assertJsonPath('data.sdk.session_id', 'provider-session-with-passport');

        Http::assertSent(static fn ($request): bool => str_contains($request->url(), '/api/v2/sdk/sessions')
            && $request->data() === [
                'phone_number' => '998901234567',
                'birth_date' => '2000-02-01',
                'pass_data' => 'AD1234567',
                'is_resident' => true,
            ]);

        $this->assertDatabaseHas('my_id_responses', [
            'correlation_id' => 'mobile-myid-correlation-1',
            'response_type' => 'session',
            'endpoint' => '/api/v2/sdk/sessions',
        ]);

        Log::shouldHaveReceived('info')->with('MyID request sending.', Mockery::on(
            static fn (array $context): bool => ($context['correlation_id'] ?? null) === 'mobile-myid-correlation-1'
                && ($context['step'] ?? null) === 'request'
                && ($context['endpoint'] ?? null) === '/api/v2/sdk/sessions'
                && ! array_key_exists('payload', $context)
        ));
        Log::shouldHaveReceived('info')->with('Client API request received.', Mockery::on(
            static fn (array $context): bool => ($context['correlation_id'] ?? null) === 'mobile-myid-correlation-1'
                && ($context['step'] ?? null) === 'client_api_request'
                && ($context['surface'] ?? null) === 'client_api'
                && ($context['path'] ?? null) === '/api/auth/myid/session'
                && ($context['client']['app_version'] ?? null) === '1.2.3'
                && ($context['client']['platform'] ?? null) === 'ios'
                && ! array_key_exists('payload', $context)
        ));
        Log::shouldHaveReceived('info')->with('Client API response sent.', Mockery::on(
            static fn (array $context): bool => ($context['correlation_id'] ?? null) === 'mobile-myid-correlation-1'
                && ($context['step'] ?? null) === 'client_api_response'
                && ($context['surface'] ?? null) === 'client_api'
                && ($context['path'] ?? null) === '/api/auth/myid/session'
                && ($context['status'] ?? null) === 201
                && ($context['successful'] ?? null) === true
                && ($context['headers']['x-correlation-id'] ?? null) === 'mobile-myid-correlation-1'
                && ! array_key_exists('body', $context)
        ));
        Log::shouldHaveReceived('info')->with('MyID response received.', Mockery::on(
            static fn (array $context): bool => ($context['correlation_id'] ?? null) === 'mobile-myid-correlation-1'
                && ($context['step'] ?? null) === 'response'
                && ($context['endpoint'] ?? null) === '/api/v2/sdk/sessions'
                && ! array_key_exists('body', $context)
        ));
    }

    public function test_myid_session_rejects_invalid_pass_data_format(): void
    {
        $this->postJson('/api/auth/myid/session', [
            'pass_data' => 'ad1234567',
            'birth_date' => '2000-02-01',
            ...$this->confirmedPhonePayload(),
            'accepted_legal_documents' => $this->acceptedAuthTermsPayload(),
        ])->assertStatus(422)
            ->assertJsonValidationErrors('pass_data');

        Http::assertNothingSent();
    }

    public function test_myid_session_requires_pass_data_and_birth_date_for_passport_flow(): void
    {
        Http::fake();

        $this->postJson('/api/auth/myid/session', [
            ...$this->confirmedPhonePayload(),
            'accepted_legal_documents' => $this->acceptedAuthTermsPayload(),
        ])->assertStatus(422)
            ->assertJsonValidationErrors(['pass_data', 'birth_date']);

        Http::assertNothingSent();
    }

    public function test_myid_session_rejects_legacy_split_passport_fields(): void
    {
        Http::fake();

        $this->postJson('/api/auth/myid/session', [
            'passport_series' => 'AD',
            'passport_number' => '1234567',
            'birth_date' => '2000-02-01',
            ...$this->confirmedPhonePayload(),
            'accepted_legal_documents' => $this->acceptedAuthTermsPayload(),
        ])->assertStatus(422)
            ->assertJsonValidationErrors(['pass_data', 'passport_series', 'passport_number']);

        Http::assertNothingSent();
    }

    public function test_it_stores_failed_myid_session_response_for_analysis(): void
    {
        Http::fakeSequence()
            ->push($this->myIdTokenPayload())
            ->push(['detail' => 'pass_data is required for passport flow'], 400);

        $response = $this->postJson('/api/auth/myid/session', [
            'pass_data' => 'AD1234567',
            'birth_date' => '2000-02-01',
            ...$this->confirmedPhonePayload(),
            'accepted_legal_documents' => $this->acceptedAuthTermsPayload(),
        ], [
            'X-Correlation-ID' => 'mobile-myid-correlation-failed',
        ]);

        $response->assertBadRequest()
            ->assertJsonPath('code', 'identity.myid.request_failed')
            ->assertJsonPath('message', 'pass_data is required for passport flow');

        $this->assertDatabaseHas('my_id_responses', [
            'correlation_id' => 'mobile-myid-correlation-failed',
            'user_identity_verification_id' => null,
            'provider' => 'myid',
            'response_type' => 'session_failed',
            'endpoint' => '/api/v2/sdk/sessions',
            'http_status' => 400,
        ]);
        $this->assertDatabaseCount('user_identity_verifications', 0);
    }

    public function test_first_login_requires_identification_and_populates_user_after_myid_completion(): void
    {
        Http::fakeSequence()
            ->push($this->myIdTokenPayload())
            ->push(['session_id' => 'provider-session-1'])
            ->push($this->myIdDataPayload([
                'first_name' => 'Ali',
                'last_name' => 'Valiyev',
                'middle_name' => 'Karim o\'g\'li',
                'pinfl' => '30101010101010',
                'birth_date' => '2000-02-01',
                'gender' => 'male',
            ]));

        $sessionResponse = $this->startMyIdSession();

        $sessionResponse->assertCreated()
            ->assertJsonPath('data.provider', 'myid')
            ->assertJsonPath('data.status', UserIdentityVerificationStatusEnum::PENDING->value)
            ->assertJsonPath('data.legal.accepted_documents.0.code', 'qarz_qurs_terms')
            ->assertJsonPath('data.legal.accepted_documents.0.version', (string) config('legal.documents.qarz_qurs_terms.version'))
            ->assertJsonPath('data.sdk.flow', 'mobile_sdk')
            ->assertJsonPath('data.sdk.session_id', 'provider-session-1')
            ->assertJsonPath('data.sdk.client_hash_id', 'demo-client-hash-id')
            ->assertJsonPath('data.sdk.client_hash', 'demo-client-hash')
            ->assertJsonPath('data.sdk.environment', 'production');

        $verificationId = (string) $sessionResponse->json('data.verification_id');
        $correlationId = (string) $sessionResponse->json('data.correlation_id');
        $this->assertSame(64, strlen($verificationId));
        $pendingVerification = $this->verificationForCompletionToken($verificationId);
        $this->assertNotSame($pendingVerification->external_id, $verificationId);

        $completeResponse = $this->postJson('/api/auth/myid/verifications/'.$verificationId.'/complete', [
            'code' => 'sdk-one-time-code',
        ]);

        $completeResponse
            ->assertOk()
            ->assertJsonPath('user.identification_status', UserIdentificationStatusEnum::VERIFIED->value)
            ->assertJsonPath('user.requires_identification', false)
            ->assertJsonPath('verification.status', UserIdentityVerificationStatusEnum::SUCCEEDED->value)
            ->assertJsonMissingPath('verification.id')
            ->assertJsonPath('verification.legal.accepted_documents.0.code', 'qarz_qurs_terms')
            ->assertJsonPath('verification.legal.accepted_documents.0.version', (string) config('legal.documents.qarz_qurs_terms.version'));

        $token = (string) $completeResponse->json('token');

        $meResponse = $this->withToken($token)->getJson('/api/me');

        $meResponse->assertOk()
            ->assertJsonPath('first_name', 'Ali')
            ->assertJsonPath('last_name', 'Valiyev')
            ->assertJsonPath('middle_name', 'Karim o\'g\'li')
            ->assertJsonPath('identification.status', UserIdentificationStatusEnum::VERIFIED->value)
            ->assertJsonPath('identification.provider', 'myid')
            ->assertJsonPath('identification.pinfl', '30101010101010')
            ->assertJsonPath('identification.date_of_birth', '2000-02-01')
            ->assertJsonPath('identification.requires_identification', false)
            ->assertJsonPath('legal.acceptance_required', false);

        $user = User::query()->wherePinfl('30101010101010')->firstOrFail();

        $this->assertSame('Ali', $user->first_name);
        $this->assertSame('Valiyev', $user->last_name);
        $this->assertSame('Karim o\'g\'li', $user->middle_name);
        $this->assertSame('30101010101010', $user->pinfl);
        $this->assertSame(UserIdentificationStatusEnum::VERIFIED, $user->identification_status);
        $this->assertSame('myid', $user->identification_provider);

        $verification = UserIdentityVerification::query()->findOrFail((int) $pendingVerification->id);

        $this->assertNotNull($verification->consent_at);

        $legalVersion = LegalDocumentVersion::query()
            ->whereHas('document', static fn ($query) => $query->where('code', 'qarz_qurs_terms'))
            ->where('version', (string) config('legal.documents.qarz_qurs_terms.version'))
            ->firstOrFail();

        $this->assertDatabaseHas('legal_acceptances', [
            'user_id' => $user->id,
            'user_identity_verification_id' => $verification->id,
            'legal_document_version_id' => $legalVersion->id,
            'context' => 'auth',
            'content_hash' => $legalVersion->content_hash,
        ]);

        $this->assertDatabaseHas('user_identity_verifications', [
            'external_id' => $verification->external_id,
            'user_id' => $user->id,
            'provider' => 'myid',
            'status' => UserIdentityVerificationStatusEnum::SUCCEEDED->value,
            'result_code' => 'SUCCESS',
        ]);
        $this->assertSame('provider-session-1', $verification->provider_session_id);
        $this->assertNull($verification->completion_token_hash);
        $this->assertNull($verification->completion_token_expires_at);

        $this->assertDatabaseHas('my_id_responses', [
            'user_id' => $user->id,
            'correlation_id' => $correlationId,
            'user_identity_verification_id' => $verification->id,
            'provider' => 'myid',
            'response_type' => 'session',
            'endpoint' => '/api/v2/sdk/sessions',
        ]);
        $this->assertDatabaseHas('my_id_responses', [
            'user_id' => $user->id,
            'correlation_id' => $correlationId,
            'user_identity_verification_id' => $verification->id,
            'provider' => 'myid',
            'response_type' => 'verification_data',
            'endpoint' => '/api/v1/sdk/data',
        ]);

        $this->postJson('/api/auth/myid/verifications/'.$verificationId.'/complete', [
            'code' => 'sdk-one-time-code',
        ])->assertNotFound()
            ->assertJsonPath('code', 'identity.verification.not_found');
    }

    public function test_it_logs_into_existing_user_by_pinfl_without_creating_duplicate_user(): void
    {
        Http::fakeSequence()
            ->push($this->myIdTokenPayload())
            ->push(['session_id' => 'provider-session-2'])
            ->push($this->myIdDataPayload([
                'first_name' => 'Existing',
                'last_name' => 'User',
                'pinfl' => '40404040404040',
                'birth_date' => '1999-12-31',
            ]));

        $user = User::factory()->create([
            'pinfl' => '40404040404040',
            'phone' => '998901234567',
            'identification_status' => UserIdentificationStatusEnum::VERIFIED,
            'identification_provider' => 'myid',
            'identified_at' => now(),
        ]);

        $verificationId = (string) $this->startMyIdSession(
            phone: '998901234567',
            birthDate: '1999-12-31',
        )
            ->json('data.verification_id');
        $verification = $this->verificationForCompletionToken($verificationId);

        $response = $this->postJson('/api/auth/myid/verifications/'.$verificationId.'/complete', [
            'code' => 'sdk-one-time-code',
        ]);

        $response->assertOk()
            ->assertJsonPath('user.id', $user->id)
            ->assertJsonPath('user.identification_status', UserIdentificationStatusEnum::VERIFIED->value);

        $this->assertDatabaseCount('users', 1);
        $this->assertDatabaseHas('user_identity_verifications', [
            'external_id' => $verification->external_id,
            'user_id' => $user->id,
            'status' => UserIdentityVerificationStatusEnum::SUCCEEDED->value,
        ]);
    }

    public function test_it_links_a_phone_seeded_user_to_myid_on_first_verification(): void
    {
        Http::fakeSequence()
            ->push($this->myIdTokenPayload())
            ->push(['session_id' => 'provider-session-3'])
            ->push($this->myIdDataPayload([
                'first_name' => 'Seeded',
                'last_name' => 'Admin',
                'pinfl' => '50505050505050',
                'birth_date' => '1998-01-05',
            ], [
                'phone' => '998909999999',
            ]));

        $user = User::factory()->create([
            'phone' => '998909999999',
            'pinfl' => null,
            'identification_status' => UserIdentificationStatusEnum::UNVERIFIED,
            'identification_provider' => null,
            'identified_at' => null,
        ]);

        $verificationId = (string) $this->startMyIdSession(
            phone: '998909999999',
            birthDate: '1998-01-05',
        )
            ->json('data.verification_id');
        $verification = $this->verificationForCompletionToken($verificationId);

        $response = $this->postJson('/api/auth/myid/verifications/'.$verificationId.'/complete', [
            'code' => 'sdk-one-time-code',
        ]);

        $response->assertOk()
            ->assertJsonPath('user.id', $user->id)
            ->assertJsonPath('user.identification_status', UserIdentificationStatusEnum::VERIFIED->value);

        $this->assertDatabaseCount('users', 1);
        $this->assertDatabaseHas('users', [
            'id' => $user->id,
            'phone' => '998909999999',
            'identification_status' => UserIdentificationStatusEnum::VERIFIED->value,
        ]);
        $this->assertSame('50505050505050', $user->fresh()->pinfl);
        $this->assertDatabaseHas('user_identity_verifications', [
            'external_id' => $verification->external_id,
            'user_id' => $user->id,
            'status' => UserIdentityVerificationStatusEnum::SUCCEEDED->value,
        ]);
    }

    public function test_it_accepts_restricted_myid_profile_with_pinfl_in_doc_data(): void
    {
        Http::fakeSequence()
            ->push($this->myIdTokenPayload())
            ->push(['session_id' => 'provider-session-restricted'])
            ->push($this->myIdDataPayload(
                [
                    'first_name' => 'Restricted',
                    'last_name' => 'Client',
                    'middle_name' => 'Data',
                    'birth_date' => '2001-03-04',
                    'gender' => 'female',
                ],
                [],
                [
                    'pinfl' => '60606060606060',
                    'pass_data' => 'AA1234567',
                ],
            ));

        $verificationId = (string) $this->startMyIdSession(
            passData: 'AA1234567',
            birthDate: '2001-03-04',
        )
            ->json('data.verification_id');

        $response = $this->postJson('/api/auth/myid/verifications/'.$verificationId.'/complete', [
            'code' => 'sdk-one-time-code',
        ]);

        $response->assertOk()
            ->assertJsonPath('user.identification_status', UserIdentificationStatusEnum::VERIFIED->value);

        $this->assertDatabaseHas('users', [
            'first_name' => 'Restricted',
            'last_name' => 'Client',
        ]);
        $user = User::query()->wherePinfl('60606060606060')->firstOrFail();
        $this->assertSame('Data', $user->middle_name);
        $this->assertSame('60606060606060', $user->pinfl);
        $this->assertSame('2001-03-04', $user->date_of_birth?->toDateString());
        $this->assertSame('female', $user->gender);
    }

    public function test_it_prefers_top_level_myid_profile_fields_over_nested_profile_fields(): void
    {
        Http::fakeSequence()
            ->push($this->myIdTokenPayload())
            ->push(['session_id' => 'provider-session-root-preferred'])
            ->push($this->myIdDataPayload(
                [
                    'first_name' => 'Nested',
                    'last_name' => 'Profile',
                    'middle_name' => 'Fallback',
                    'pinfl' => '11111111111111',
                    'birth_date' => '1990-01-01',
                    'gender' => '2',
                ],
                [],
                [
                    'pinfl' => '22222222222222',
                    'pass_data' => 'AD1234567',
                ],
                [
                    'first_name' => 'Root',
                    'last_name' => 'Preferred',
                    'middle_name' => 'Value',
                    'pinfl' => '33333333333333',
                    'birth_date' => '1997-03-09',
                    'gender' => '1',
                    'pass_data' => 'AD1234567',
                ],
            ));

        $verificationId = (string) $this->startMyIdSession(birthDate: '1997-03-09')
            ->json('data.verification_id');

        $response = $this->postJson('/api/auth/myid/verifications/'.$verificationId.'/complete', [
            'code' => 'sdk-one-time-code',
        ]);

        $response->assertOk()
            ->assertJsonPath('user.identification_status', UserIdentificationStatusEnum::VERIFIED->value);

        $token = (string) $response->json('token');

        $this->withToken($token)
            ->getJson('/api/me')
            ->assertOk()
            ->assertJsonPath('first_name', 'Root')
            ->assertJsonPath('last_name', 'Preferred')
            ->assertJsonPath('middle_name', 'Value')
            ->assertJsonPath('identification.pinfl', '33333333333333')
            ->assertJsonPath('identification.date_of_birth', '1997-03-09')
            ->assertJsonPath('identification.gender', '1');
    }

    public function test_it_stores_restricted_myid_response_even_when_pinfl_is_missing(): void
    {
        Http::fakeSequence()
            ->push($this->myIdTokenPayload())
            ->push(['session_id' => 'provider-session-missing-pinfl'])
            ->push($this->myIdDataPayload([
                'first_name' => 'Missing',
                'last_name' => 'Pinfl',
                'birth_date' => '2000-02-01',
            ]));

        $verificationId = (string) $this->startMyIdSession()
            ->json('data.verification_id');

        $response = $this->postJson('/api/auth/myid/verifications/'.$verificationId.'/complete', [
            'code' => 'sdk-one-time-code',
        ]);

        $response->assertStatus(422)
            ->assertJsonPath('code', 'identity.profile.pinfl_required');

        $verification = $this->verificationForCompletionToken($verificationId);

        $this->assertDatabaseHas('my_id_responses', [
            'user_identity_verification_id' => $verification->id,
            'provider' => 'myid',
            'response_type' => 'verification_data',
            'endpoint' => '/api/v1/sdk/data',
        ]);
        $this->assertDatabaseHas('user_identity_verifications', [
            'external_id' => $verification->external_id,
            'status' => UserIdentityVerificationStatusEnum::PENDING->value,
        ]);
    }

    public function test_foreign_valid_myid_result_cannot_complete_another_phone_verified_session(): void
    {
        $foreignResult = $this->myIdDataPayload(
            [
                'first_name' => 'Foreign',
                'last_name' => 'Identity',
                'pinfl' => '70707070707070',
                'birth_date' => '1991-07-08',
            ],
            ['phone' => '998909999999'],
            ['pass_data' => 'AB7654321'],
        );
        $foreignResult['data']['pass_data'] = 'AB7654321';
        $foreignResult['data']['session_id'] = 'foreign-provider-session';

        Http::fakeSequence()
            ->push($this->myIdTokenPayload())
            ->push(['session_id' => 'victim-provider-session'])
            ->push($foreignResult);

        $completionToken = (string) $this->startMyIdSession()->json('data.verification_id');
        $verification = $this->verificationForCompletionToken($completionToken);

        $this->postJson('/api/auth/myid/verifications/'.$completionToken.'/complete', [
            'code' => 'valid-code-from-foreign-session',
        ])->assertConflict()
            ->assertJsonMissingPath('token')
            ->assertJsonPath('code', 'identity.verification.session_mismatch');

        $this->assertSame(UserIdentityVerificationStatusEnum::PENDING, $verification->refresh()->status);
        $this->assertNotNull($verification->completion_token_hash);
        $this->assertDatabaseHas('my_id_responses', [
            'user_identity_verification_id' => $verification->id,
            'response_type' => 'verification_data_failed',
            'endpoint' => '/api/v1/sdk/data',
            'http_status' => 200,
        ]);
        $this->assertDatabaseMissing('users', [
            'pinfl_hash' => \App\Domain\Identity\Support\IdentityLookupHash::pinfl('70707070707070'),
        ]);
    }

    public function test_foreign_provider_session_is_rejected_even_when_identity_fields_match(): void
    {
        $foreignSessionResult = $this->myIdDataPayload(
            [
                'first_name' => 'Matching',
                'last_name' => 'Identity',
                'pinfl' => '80808080808080',
                'birth_date' => '2000-02-01',
            ],
            ['phone' => '998901234567'],
        );
        $foreignSessionResult['data']['session_id'] = 'foreign-provider-session';

        Http::fakeSequence()
            ->push($this->myIdTokenPayload())
            ->push(['session_id' => 'expected-provider-session'])
            ->push($foreignSessionResult);

        $completionToken = (string) $this->startMyIdSession()->json('data.verification_id');

        $this->postJson('/api/auth/myid/verifications/'.$completionToken.'/complete', [
            'code' => 'valid-code-from-foreign-session',
        ])->assertConflict()
            ->assertJsonMissingPath('token')
            ->assertJsonPath('code', 'identity.verification.session_mismatch');
    }

    public function test_invalid_provider_birth_date_cannot_roll_over_to_the_bound_date(): void
    {
        Http::fakeSequence()
            ->push($this->myIdTokenPayload())
            ->push(['session_id' => 'provider-session-invalid-date'])
            ->push($this->myIdDataPayload([
                'first_name' => 'Invalid',
                'last_name' => 'Date',
                'pinfl' => '81818181818181',
                'birth_date' => '2000-02-31',
            ]));

        $completionToken = (string) $this->startMyIdSession(birthDate: '2000-03-02')
            ->json('data.verification_id');

        $this->postJson('/api/auth/myid/verifications/'.$completionToken.'/complete', [
            'code' => 'sdk-code-with-invalid-date',
        ])->assertConflict()
            ->assertJsonMissingPath('token')
            ->assertJsonPath('code', 'identity.verification.session_mismatch');
    }

    public function test_conflicting_provider_identity_aliases_are_rejected(): void
    {
        $conflictingResult = $this->myIdDataPayload(
            [
                'first_name' => 'Conflicting',
                'last_name' => 'Identity',
                'pinfl' => '82828282828282',
                'birth_date' => '1999-01-01',
            ],
            ['phone' => '998901234567'],
            ['pass_data' => 'AB7654321'],
        );
        $conflictingResult['data']['birth_date'] = '2000-02-01';
        $conflictingResult['data']['pass_data'] = 'AD1234567';

        Http::fakeSequence()
            ->push($this->myIdTokenPayload())
            ->push(['session_id' => 'provider-session-conflicting-aliases'])
            ->push($conflictingResult);

        $completionToken = (string) $this->startMyIdSession()->json('data.verification_id');

        $this->postJson('/api/auth/myid/verifications/'.$completionToken.'/complete', [
            'code' => 'sdk-code-with-conflicting-aliases',
        ])->assertConflict()
            ->assertJsonMissingPath('token')
            ->assertJsonPath('code', 'identity.verification.session_mismatch');
    }

    public function test_phone_binding_change_rejects_completion_before_provider_lookup(): void
    {
        Http::fakeSequence()
            ->push($this->myIdTokenPayload())
            ->push(['session_id' => 'provider-session-phone-binding']);

        $completionToken = (string) $this->startMyIdSession()->json('data.verification_id');
        $verification = $this->verificationForCompletionToken($completionToken);
        User::query()->findOrFail((int) $verification->user_id)
            ->forceFill(['phone' => '998909999999'])
            ->save();

        $this->postJson('/api/auth/myid/verifications/'.$completionToken.'/complete', [
            'code' => 'unused-sdk-code',
        ])->assertConflict()
            ->assertJsonMissingPath('token')
            ->assertJsonPath('code', 'identity.verification.session_binding_invalid');

        Http::assertSentCount(2);
    }

    public function test_expired_myid_completion_capability_is_rejected_before_provider_lookup(): void
    {
        Http::fakeSequence()
            ->push($this->myIdTokenPayload())
            ->push(['session_id' => 'provider-session-expired']);

        $completionToken = (string) $this->startMyIdSession()->json('data.verification_id');
        $verification = $this->verificationForCompletionToken($completionToken);
        $verification->forceFill(['completion_token_expires_at' => now()->subSecond()])->save();

        $this->postJson('/api/auth/myid/verifications/'.$completionToken.'/complete', [
            'code' => 'unused-sdk-code',
        ])->assertNotFound()
            ->assertJsonMissingPath('token')
            ->assertJsonPath('code', 'identity.verification.not_found');

        Http::assertSentCount(2);
        $this->assertSame(UserIdentityVerificationStatusEnum::PENDING, $verification->refresh()->status);
    }

    public function test_verified_user_cannot_change_legal_name_manually(): void
    {
        $user = User::factory()->create([
            'identification_status' => UserIdentificationStatusEnum::VERIFIED,
            'identification_provider' => 'myid',
            'identified_at' => now(),
        ]);

        Sanctum::actingAs($user);

        $this->putJson('/api/me/name', [
            'first_name' => 'Manual',
            'last_name' => 'Override',
        ])->assertStatus(409)
            ->assertJsonPath('code', 'identity.name_locked');
    }

    public function test_failed_myid_auth_attempt_does_not_issue_a_token(): void
    {
        Http::fakeSequence()
            ->push($this->myIdTokenPayload())
            ->push(['session_id' => 'provider-session-4'])
            ->push(['detail' => 'MyID verification failed'], 400);

        $verificationId = (string) $this->startMyIdSession()
            ->json('data.verification_id');
        $verification = $this->verificationForCompletionToken($verificationId);

        $response = $this->postJson('/api/auth/myid/verifications/'.$verificationId.'/complete', [
            'code' => 'bad-sdk-code',
        ]);

        $response->assertBadRequest()
            ->assertJsonMissingPath('token')
            ->assertJsonPath('code', 'identity.myid.request_failed');

        $this->assertDatabaseHas('user_identity_verifications', [
            'external_id' => $verification->external_id,
            'status' => UserIdentityVerificationStatusEnum::PENDING->value,
        ]);

        $this->assertDatabaseHas('my_id_responses', [
            'user_identity_verification_id' => $verification->id,
            'provider' => 'myid',
            'response_type' => 'verification_data_failed',
            'endpoint' => '/api/v1/sdk/data',
            'http_status' => 400,
        ]);
    }

    /**
     * @return array<string,mixed>
     */
    private function myIdTokenPayload(): array
    {
        return [
            'access_token' => 'demo-access-token',
            'expires_in' => 604800,
            'token_type' => 'Bearer',
        ];
    }

    private function startMyIdSession(
        string $phone = '998901234567',
        string $passData = 'AD1234567',
        string $birthDate = '2000-02-01',
    ): TestResponse {
        return $this->postJson('/api/auth/myid/session', [
            'pass_data' => $passData,
            'birth_date' => $birthDate,
            ...$this->confirmedPhonePayload($phone),
            'accepted_legal_documents' => $this->acceptedAuthTermsPayload(),
        ])->assertCreated();
    }

    private function verificationForCompletionToken(string $completionToken): UserIdentityVerification
    {
        return UserIdentityVerification::query()
            ->where('completion_token_hash', hash('sha256', $completionToken))
            ->firstOrFail();
    }

    /**
     * @return array{phone_number: string, phone_confirmation_token: string}
     */
    private function confirmedPhonePayload(string $phone = '998901234567'): array
    {
        $this->postJson('/api/auth/phone/otp', [
            'phone' => $phone,
        ])->assertCreated();

        $response = $this->postJson('/api/auth/phone/verify', [
            'phone' => $phone,
            'otp' => '111111',
        ])->assertOk();

        return [
            'phone_number' => $phone,
            'phone_confirmation_token' => (string) $response->json('data.phone_confirmation_token'),
        ];
    }

    /**
     * @return array<int,array<string,string>>
     */
    private function acceptedAuthTermsPayload(): array
    {
        return [
            [
                'code' => 'qarz_qurs_terms',
                'version' => (string) config('legal.documents.qarz_qurs_terms.version'),
            ],
        ];
    }

    /**
     * @param  array<string,mixed>  $commonData
     * @param  array<string,mixed>  $contacts
     * @param  array<string,mixed>  $docData
     * @param  array<string,mixed>  $rootProfile
     * @return array<string,mixed>
     */
    private function myIdDataPayload(array $commonData, array $contacts = [], array $docData = [], array $rootProfile = []): array
    {
        $passData = (string) ($rootProfile['pass_data'] ?? $docData['pass_data'] ?? $commonData['pass_data'] ?? 'AD1234567');

        return [
            'data' => [
                'comparison_value' => 0.9876,
                'pass_data' => $passData,
                'job_id' => '550e8400-e29b-41d4-a716-446655440000',
                'profile' => $rootProfile + [
                    'common_data' => $commonData,
                    'doc_data' => $docData + [
                        'pass_data' => $passData,
                    ],
                    'contacts' => $contacts,
                ],
            ],
            'reuid' => [
                'expires_at' => 1819219200,
                'value' => '9b7e597e-893e-4e11-92cf-f4e7d4f923b1',
            ],
        ];
    }
}
