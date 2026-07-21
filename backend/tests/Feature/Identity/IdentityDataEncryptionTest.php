<?php

declare(strict_types=1);

namespace Tests\Feature\Identity;

use App\Domain\Identity\Enums\UserIdentificationStatusEnum;
use App\Domain\Identity\Enums\UserIdentityVerificationStatusEnum;
use App\Domain\Identity\Models\MyIdResponse;
use App\Domain\Identity\Models\UserIdentityVerification;
use App\Domain\Identity\Support\IdentityLookupHash;
use App\Domain\Users\Enums\UserStatusEnum;
use App\Domain\Users\Models\User;
use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\QueryException;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;
use Illuminate\Support\Str;
use Tests\TestCase;

final class IdentityDataEncryptionTest extends TestCase
{
    use RefreshDatabase;

    public function test_identity_models_encrypt_sensitive_values_but_preserve_read_behavior(): void
    {
        $user = User::factory()->create([
            'phone' => '998901112233',
            'first_name' => 'PlainFirst',
            'last_name' => 'PlainLast',
            'middle_name' => 'SensitiveMiddle',
            'pinfl' => '12345678901234',
            'date_of_birth' => '1994-06-15',
            'gender' => 'sensitive-gender',
            'identity_profile' => [
                'passport' => 'AA7654321',
                'profile_marker' => 'sensitive-user-profile',
            ],
        ]);

        $verification = UserIdentityVerification::query()->create([
            'user_id' => $user->id,
            'provider' => 'myid',
            'status' => UserIdentityVerificationStatusEnum::SUCCEEDED,
            'external_id' => (string) Str::uuid(),
            'provider_session_id' => 'sensitive-provider-session',
            'result_code' => 'SUCCESS',
            'comparison_value' => '0.9876',
            'requested_at' => now(),
            'completed_at' => now(),
            'sdk_payload' => [
                'session_id' => 'sensitive-sdk-session',
            ],
            'profile_payload' => [
                'passport' => 'AB1234567',
                'profile_marker' => 'sensitive-verification-profile',
            ],
            'provider_payload' => [
                'provider_marker' => 'sensitive-provider-payload',
            ],
        ]);

        $response = MyIdResponse::query()->create([
            'user_id' => $user->id,
            'correlation_id' => 'plain-audit-correlation',
            'user_identity_verification_id' => $verification->id,
            'provider' => 'myid',
            'response_type' => MyIdResponse::TYPE_VERIFICATION_DATA,
            'endpoint' => '/api/v1/sdk/data',
            'http_status' => 200,
            'received_at' => now(),
            'response_payload' => [
                'passport' => 'AC9876543',
                'session_id' => 'sensitive-response-session',
            ],
            'profile_payload' => [
                'profile_marker' => 'sensitive-response-profile',
            ],
        ]);

        $rawUser = $this->databaseRow('users', (int) $user->id);
        $rawVerification = $this->databaseRow('user_identity_verifications', (int) $verification->id);
        $rawResponse = $this->databaseRow('my_id_responses', (int) $response->id);

        $this->assertSame('998901112233', $rawUser['phone']);
        $this->assertSame('PlainFirst', $rawUser['first_name']);
        $this->assertSame('PlainLast', $rawUser['last_name']);
        $this->assertSame('myid', $rawVerification['provider']);
        $this->assertSame('plain-audit-correlation', $rawResponse['correlation_id']);
        $this->assertSame(IdentityLookupHash::pinfl('12345678901234'), $rawUser['pinfl_hash']);

        $secrets = [
            'SensitiveMiddle',
            '12345678901234',
            '1994-06-15',
            'sensitive-gender',
            'AA7654321',
            'sensitive-user-profile',
            'sensitive-provider-session',
            '0.9876',
            'sensitive-sdk-session',
            'AB1234567',
            'sensitive-verification-profile',
            'sensitive-provider-payload',
            'AC9876543',
            'sensitive-response-session',
            'sensitive-response-profile',
        ];

        $this->assertEncryptedColumns($rawUser, [
            'middle_name',
            'pinfl',
            'date_of_birth',
            'gender',
            'identity_profile',
        ], $secrets);
        $this->assertEncryptedColumns($rawVerification, [
            'provider_session_id',
            'comparison_value',
            'sdk_payload',
            'profile_payload',
            'provider_payload',
        ], $secrets);
        $this->assertEncryptedColumns($rawResponse, [
            'response_payload',
            'profile_payload',
        ], $secrets);
        $this->assertStringNotContainsString('12345678901234', (string) $rawUser['pinfl_hash']);

        $storedUser = User::query()->wherePinfl('12345678901234')->firstOrFail();
        $this->assertSame((int) $user->id, (int) $storedUser->id);
        $this->assertNull(User::query()->wherePinfl('1234567890123')->first());
        $this->assertSame('SensitiveMiddle', $storedUser->middle_name);
        $this->assertSame('12345678901234', $storedUser->pinfl);
        $this->assertSame('1994-06-15', $storedUser->date_of_birth?->toDateString());
        $this->assertSame('sensitive-gender', $storedUser->gender);
        $this->assertSame([
            'passport' => 'AA7654321',
            'profile_marker' => 'sensitive-user-profile',
        ], $storedUser->identity_profile);

        $storedVerification = $verification->fresh();
        $this->assertSame('sensitive-provider-session', $storedVerification->provider_session_id);
        $this->assertSame('0.9876', $storedVerification->comparison_value);
        $this->assertSame(['session_id' => 'sensitive-sdk-session'], $storedVerification->sdk_payload);
        $this->assertSame('AB1234567', $storedVerification->profile_payload['passport']);
        $this->assertSame(
            ['provider_marker' => 'sensitive-provider-payload'],
            $storedVerification->provider_payload,
        );

        $storedResponse = $response->fresh();
        $this->assertSame('AC9876543', $storedResponse->response_payload['passport']);
        $this->assertSame(
            ['profile_marker' => 'sensitive-response-profile'],
            $storedResponse->profile_payload,
        );
    }

    public function test_pinfl_blind_index_preserves_uniqueness(): void
    {
        User::factory()->create([
            'phone' => '998901112234',
            'pinfl' => '22345678901234',
        ]);

        $this->expectException(QueryException::class);

        User::factory()->create([
            'phone' => '998901112235',
            'pinfl' => '22345678901234',
        ]);
    }

    public function test_pinfl_write_fails_closed_without_the_dedicated_lookup_key(): void
    {
        config()->set('identity.lookup_key', null);

        $this->expectException(\RuntimeException::class);
        $this->expectExceptionMessage('IDENTITY_LOOKUP_KEY must be configured');

        User::factory()->create([
            'phone' => '998901112237',
            'pinfl' => '42345678901234',
        ]);
    }

    public function test_migration_rejects_legacy_pinfls_that_share_a_canonical_hash(): void
    {
        $migration = $this->identityMigration();
        $migration->down();

        try {
            DB::table('users')->insert([
                [
                    'phone' => '998901112238',
                    'pinfl' => '52345678901234',
                ],
                [
                    'phone' => '998901112239',
                    'pinfl' => ' 52345678901234',
                ],
            ]);

            try {
                $migration->up();
                $this->fail('The migration accepted duplicate canonical PINFL hashes.');
            } catch (\RuntimeException $exception) {
                $this->assertStringContainsString('Duplicate PINFL lookup hashes', $exception->getMessage());
            }
        } finally {
            DB::table('users')->whereIn('phone', ['998901112238', '998901112239'])->delete();
            $migration->up();
        }
    }

    public function test_migration_encrypts_legacy_rows_and_can_restore_plaintext_for_rollback(): void
    {
        $migration = $this->identityMigration();
        $migration->down();

        try {
            $now = now()->toDateTimeString();
            $userId = DB::table('users')->insertGetId([
                'phone' => '998901112236',
                'first_name' => 'LegacyFirst',
                'last_name' => 'LegacyLast',
                'middle_name' => 'LegacySensitiveMiddle',
                'role' => 'user',
                'status' => UserStatusEnum::ACTIVE->value,
                'identification_status' => UserIdentificationStatusEnum::VERIFIED->value,
                'identification_provider' => 'myid',
                'pinfl' => '32345678901234',
                'date_of_birth' => '1991-02-03',
                'gender' => 'legacy-sensitive-gender',
                'identified_at' => $now,
                'identity_profile' => json_encode([
                    'passport' => 'AD1122334',
                    'profile_marker' => 'legacy-user-profile',
                ], JSON_THROW_ON_ERROR),
                'created_at' => $now,
                'updated_at' => $now,
            ]);
            $verificationId = DB::table('user_identity_verifications')->insertGetId([
                'user_id' => $userId,
                'provider' => 'myid',
                'status' => UserIdentityVerificationStatusEnum::SUCCEEDED->value,
                'external_id' => (string) Str::uuid(),
                'provider_session_id' => 'legacy-provider-session',
                'result_code' => 'SUCCESS',
                'comparison_value' => '0.4321',
                'requested_at' => $now,
                'completed_at' => $now,
                'sdk_payload' => json_encode(['session_id' => 'legacy-sdk-session'], JSON_THROW_ON_ERROR),
                'profile_payload' => json_encode(['passport' => 'AE5566778'], JSON_THROW_ON_ERROR),
                'provider_payload' => json_encode(['marker' => 'legacy-provider-payload'], JSON_THROW_ON_ERROR),
                'created_at' => $now,
                'updated_at' => $now,
            ]);
            $responseId = DB::table('my_id_responses')->insertGetId([
                'user_id' => $userId,
                'correlation_id' => 'legacy-audit-correlation',
                'user_identity_verification_id' => $verificationId,
                'provider' => 'myid',
                'response_type' => MyIdResponse::TYPE_VERIFICATION_DATA,
                'endpoint' => '/api/v1/sdk/data',
                'http_status' => 200,
                'received_at' => $now,
                'response_payload' => json_encode([
                    'passport' => 'AF9988776',
                    'session_id' => 'legacy-response-session',
                ], JSON_THROW_ON_ERROR),
                'profile_payload' => json_encode(['marker' => 'legacy-response-profile'], JSON_THROW_ON_ERROR),
                'created_at' => $now,
                'updated_at' => $now,
            ]);

            $migration->up();

            $rawUser = $this->databaseRow('users', $userId);
            $rawVerification = $this->databaseRow('user_identity_verifications', $verificationId);
            $rawResponse = $this->databaseRow('my_id_responses', $responseId);
            $legacySecrets = [
                'LegacySensitiveMiddle',
                '32345678901234',
                '1991-02-03',
                'legacy-sensitive-gender',
                'AD1122334',
                'legacy-user-profile',
                'legacy-provider-session',
                '0.4321',
                'legacy-sdk-session',
                'AE5566778',
                'legacy-provider-payload',
                'AF9988776',
                'legacy-response-session',
                'legacy-response-profile',
            ];

            $this->assertEncryptedColumns($rawUser, [
                'middle_name',
                'pinfl',
                'date_of_birth',
                'gender',
                'identity_profile',
            ], $legacySecrets);
            $this->assertEncryptedColumns($rawVerification, [
                'provider_session_id',
                'comparison_value',
                'sdk_payload',
                'profile_payload',
                'provider_payload',
            ], $legacySecrets);
            $this->assertEncryptedColumns($rawResponse, [
                'response_payload',
                'profile_payload',
            ], $legacySecrets);
            $this->assertSame('32345678901234', User::query()->findOrFail($userId)->pinfl);
            $this->assertSame(
                'legacy-provider-session',
                UserIdentityVerification::query()->findOrFail($verificationId)->provider_session_id,
            );
            $this->assertSame(
                'AF9988776',
                MyIdResponse::query()->findOrFail($responseId)->response_payload['passport'],
            );

            $migration->up();
            $this->assertSame(
                $rawUser['pinfl'],
                DB::table('users')->where('id', $userId)->value('pinfl'),
                'Retrying the migration must not double-encrypt existing ciphertext.',
            );

            $migration->down();

            $plainUser = $this->databaseRow('users', $userId);
            $plainVerification = $this->databaseRow('user_identity_verifications', $verificationId);
            $plainResponse = $this->databaseRow('my_id_responses', $responseId);
            $this->assertSame('LegacySensitiveMiddle', $plainUser['middle_name']);
            $this->assertSame('32345678901234', $plainUser['pinfl']);
            $this->assertSame('1991-02-03', $plainUser['date_of_birth']);
            $this->assertSame('legacy-sensitive-gender', $plainUser['gender']);
            $this->assertSame('AD1122334', json_decode($plainUser['identity_profile'], true)['passport']);
            $this->assertSame('legacy-provider-session', $plainVerification['provider_session_id']);
            $this->assertSame('0.4321', (string) $plainVerification['comparison_value']);
            $this->assertSame('legacy-sdk-session', json_decode($plainVerification['sdk_payload'], true)['session_id']);
            $this->assertSame('AF9988776', json_decode($plainResponse['response_payload'], true)['passport']);
            $this->assertFalse(Schema::hasColumn('users', 'pinfl_hash'));
        } finally {
            $migration->up();
        }
    }

    /**
     * @param  array<string,mixed>  $row
     * @param  list<string>  $columns
     * @param  list<string>  $plaintextValues
     */
    private function assertEncryptedColumns(array $row, array $columns, array $plaintextValues): void
    {
        foreach ($columns as $column) {
            $raw = $row[$column] ?? null;
            $this->assertIsString($raw, $column.' should contain ciphertext.');

            foreach ($plaintextValues as $plaintext) {
                $this->assertStringNotContainsString($plaintext, $raw, $column.' leaked plaintext.');
            }

            $decoded = base64_decode($raw, true);
            $this->assertIsString($decoded, $column.' is not a Laravel encrypted payload.');
            $envelope = json_decode($decoded, true);
            $this->assertIsArray($envelope, $column.' is not a Laravel encrypted payload.');
            $this->assertArrayHasKey('iv', $envelope);
            $this->assertArrayHasKey('value', $envelope);
            $this->assertArrayHasKey('mac', $envelope);
        }
    }

    private function identityMigration(): Migration
    {
        $migration = require database_path('migrations/2026_07_21_000001_encrypt_identity_data_at_rest.php');
        $this->assertInstanceOf(Migration::class, $migration);

        return $migration;
    }

    /** @return array<string,mixed> */
    private function databaseRow(string $table, int $id): array
    {
        $row = DB::table($table)->where('id', $id)->first();
        $this->assertNotNull($row);

        return (array) $row;
    }
}
