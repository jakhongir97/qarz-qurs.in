<?php

declare(strict_types=1);

use App\Domain\Identity\Support\IdentityLookupHash;
use Illuminate\Contracts\Encryption\DecryptException;
use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Crypt;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    private const USER_STRING_COLUMNS = [
        'middle_name',
        'pinfl',
        'date_of_birth',
        'gender',
    ];

    private const USER_JSON_COLUMNS = [
        'identity_profile',
    ];

    private const VERIFICATION_STRING_COLUMNS = [
        'provider_session_id',
        'comparison_value',
    ];

    private const VERIFICATION_JSON_COLUMNS = [
        'sdk_payload',
        'profile_payload',
        'provider_payload',
    ];

    private const RESPONSE_JSON_COLUMNS = [
        'response_payload',
        'profile_payload',
    ];

    public function up(): void
    {
        $this->assertEncryptionConfigured();
        IdentityLookupHash::assertConfigured();

        $this->ensurePinflHashColumn();
        $this->backfillPinflHashes();
        $this->assertPinflHashesAreUnique();
        $this->ensurePinflHashUniqueIndex();
        $this->dropPlaintextPinflUniqueIndex();
        $this->makeSensitiveColumnsLongText();

        $this->transformTable('users', self::USER_STRING_COLUMNS, self::USER_JSON_COLUMNS, true);
        $this->transformTable(
            'user_identity_verifications',
            self::VERIFICATION_STRING_COLUMNS,
            self::VERIFICATION_JSON_COLUMNS,
            true,
        );
        $this->transformTable('my_id_responses', [], self::RESPONSE_JSON_COLUMNS, true);
    }

    public function down(): void
    {
        $this->assertEncryptionConfigured();

        $this->transformTable('my_id_responses', [], self::RESPONSE_JSON_COLUMNS, false);
        $this->transformTable(
            'user_identity_verifications',
            self::VERIFICATION_STRING_COLUMNS,
            self::VERIFICATION_JSON_COLUMNS,
            false,
        );
        $this->transformTable('users', self::USER_STRING_COLUMNS, self::USER_JSON_COLUMNS, false);

        $this->restoreSensitiveColumnTypes();
        $this->ensurePlaintextPinflUniqueIndex();
        $this->dropPinflHashColumn();
    }

    private function assertEncryptionConfigured(): void
    {
        $probe = Crypt::encryptString('identity-encryption-preflight');
        if (! hash_equals('identity-encryption-preflight', Crypt::decryptString($probe))) {
            throw new \RuntimeException('APP_KEY encryption preflight failed.');
        }
    }

    private function ensurePinflHashColumn(): void
    {
        if (Schema::hasColumn('users', 'pinfl_hash')) {
            return;
        }

        Schema::table('users', static function (Blueprint $table): void {
            $table->char('pinfl_hash', 64)->nullable()->after('pinfl');
        });
    }

    private function backfillPinflHashes(): void
    {
        DB::table('users')
            ->select(['id', 'pinfl', 'pinfl_hash'])
            ->orderBy('id')
            ->chunkById(100, function ($users): void {
                foreach ($users as $user) {
                    $pinfl = $user->pinfl === null
                        ? null
                        : $this->plaintext((string) $user->pinfl, 'users.'.$user->id.'.pinfl')[0];
                    $expectedHash = IdentityLookupHash::pinfl($pinfl);
                    $storedHash = $user->pinfl_hash === null ? null : (string) $user->pinfl_hash;

                    if ($storedHash !== null
                        && ($expectedHash === null || ! hash_equals($storedHash, $expectedHash))) {
                        throw new \RuntimeException(
                            'PINFL lookup hash mismatch detected; verify IDENTITY_LOOKUP_KEY before rerunning the migration.'
                        );
                    }

                    if ($storedHash !== $expectedHash) {
                        DB::table('users')
                            ->where('id', $user->id)
                            ->update(['pinfl_hash' => $expectedHash]);
                    }
                }
            });
    }

    private function assertPinflHashesAreUnique(): void
    {
        $hasDuplicate = DB::table('users')
            ->select('pinfl_hash')
            ->whereNotNull('pinfl_hash')
            ->groupBy('pinfl_hash')
            ->havingRaw('COUNT(*) > 1')
            ->limit(1)
            ->exists();

        if ($hasDuplicate) {
            throw new \RuntimeException(
                'Duplicate PINFL lookup hashes detected; resolve duplicate identities before encrypting PINFL values.'
            );
        }

        if (DB::table('users')->whereNotNull('pinfl')->whereNull('pinfl_hash')->exists()) {
            throw new \RuntimeException('PINFL hash backfill was incomplete; migration stopped before plaintext removal.');
        }
    }

    private function ensurePinflHashUniqueIndex(): void
    {
        if (Schema::hasIndex('users', 'users_pinfl_hash_unique')) {
            return;
        }

        Schema::table('users', static function (Blueprint $table): void {
            $table->unique('pinfl_hash', 'users_pinfl_hash_unique');
        });
    }

    private function dropPlaintextPinflUniqueIndex(): void
    {
        if (! Schema::hasIndex('users', 'users_pinfl_unique')) {
            return;
        }

        Schema::table('users', static function (Blueprint $table): void {
            $table->dropUnique('users_pinfl_unique');
        });
    }

    private function makeSensitiveColumnsLongText(): void
    {
        $driver = DB::connection()->getDriverName();
        if ($driver === 'sqlite') {
            return;
        }

        if ($driver === 'pgsql') {
            DB::statement(<<<'SQL'
                ALTER TABLE "users"
                    ALTER COLUMN "middle_name" TYPE TEXT USING "middle_name"::text,
                    ALTER COLUMN "pinfl" TYPE TEXT USING "pinfl"::text,
                    ALTER COLUMN "date_of_birth" TYPE TEXT USING "date_of_birth"::text,
                    ALTER COLUMN "gender" TYPE TEXT USING "gender"::text,
                    ALTER COLUMN "identity_profile" TYPE TEXT USING "identity_profile"::text
                SQL);
            DB::statement(<<<'SQL'
                ALTER TABLE "user_identity_verifications"
                    ALTER COLUMN "provider_session_id" TYPE TEXT USING "provider_session_id"::text,
                    ALTER COLUMN "comparison_value" TYPE TEXT USING "comparison_value"::text,
                    ALTER COLUMN "sdk_payload" TYPE TEXT USING "sdk_payload"::text,
                    ALTER COLUMN "profile_payload" TYPE TEXT USING "profile_payload"::text,
                    ALTER COLUMN "provider_payload" TYPE TEXT USING "provider_payload"::text
                SQL);
            DB::statement(<<<'SQL'
                ALTER TABLE "my_id_responses"
                    ALTER COLUMN "response_payload" TYPE TEXT USING "response_payload"::text,
                    ALTER COLUMN "profile_payload" TYPE TEXT USING "profile_payload"::text
                SQL);

            return;
        }

        Schema::table('users', static function (Blueprint $table): void {
            $table->longText('middle_name')->nullable()->change();
            $table->longText('pinfl')->nullable()->change();
            $table->longText('date_of_birth')->nullable()->change();
            $table->longText('gender')->nullable()->change();
            $table->longText('identity_profile')->nullable()->change();
        });
        Schema::table('user_identity_verifications', static function (Blueprint $table): void {
            $table->longText('provider_session_id')->nullable()->change();
            $table->longText('comparison_value')->nullable()->change();
            $table->longText('sdk_payload')->nullable()->change();
            $table->longText('profile_payload')->nullable()->change();
            $table->longText('provider_payload')->nullable()->change();
        });
        Schema::table('my_id_responses', static function (Blueprint $table): void {
            $table->longText('response_payload')->change();
            $table->longText('profile_payload')->nullable()->change();
        });
    }

    private function restoreSensitiveColumnTypes(): void
    {
        $driver = DB::connection()->getDriverName();
        if ($driver === 'sqlite') {
            return;
        }

        if ($driver === 'pgsql') {
            DB::statement(<<<'SQL'
                ALTER TABLE "users"
                    ALTER COLUMN "middle_name" TYPE VARCHAR(100) USING "middle_name"::varchar(100),
                    ALTER COLUMN "pinfl" TYPE VARCHAR(32) USING "pinfl"::varchar(32),
                    ALTER COLUMN "date_of_birth" TYPE DATE USING "date_of_birth"::date,
                    ALTER COLUMN "gender" TYPE VARCHAR(32) USING "gender"::varchar(32),
                    ALTER COLUMN "identity_profile" TYPE JSON USING "identity_profile"::json
                SQL);
            DB::statement(<<<'SQL'
                ALTER TABLE "user_identity_verifications"
                    ALTER COLUMN "provider_session_id" TYPE VARCHAR(191) USING "provider_session_id"::varchar(191),
                    ALTER COLUMN "comparison_value" TYPE NUMERIC(5, 4) USING "comparison_value"::numeric(5, 4),
                    ALTER COLUMN "sdk_payload" TYPE JSON USING "sdk_payload"::json,
                    ALTER COLUMN "profile_payload" TYPE JSON USING "profile_payload"::json,
                    ALTER COLUMN "provider_payload" TYPE JSON USING "provider_payload"::json
                SQL);
            DB::statement(<<<'SQL'
                ALTER TABLE "my_id_responses"
                    ALTER COLUMN "response_payload" TYPE JSON USING "response_payload"::json,
                    ALTER COLUMN "profile_payload" TYPE JSON USING "profile_payload"::json
                SQL);

            return;
        }

        Schema::table('users', static function (Blueprint $table): void {
            $table->string('middle_name', 100)->nullable()->change();
            $table->string('pinfl', 32)->nullable()->change();
            $table->date('date_of_birth')->nullable()->change();
            $table->string('gender', 32)->nullable()->change();
            $table->json('identity_profile')->nullable()->change();
        });
        Schema::table('user_identity_verifications', static function (Blueprint $table): void {
            $table->string('provider_session_id', 191)->nullable()->change();
            $table->decimal('comparison_value', 5, 4)->nullable()->change();
            $table->json('sdk_payload')->nullable()->change();
            $table->json('profile_payload')->nullable()->change();
            $table->json('provider_payload')->nullable()->change();
        });
        Schema::table('my_id_responses', static function (Blueprint $table): void {
            $table->json('response_payload')->change();
            $table->json('profile_payload')->nullable()->change();
        });
    }

    /**
     * @param  list<string>  $stringColumns
     * @param  list<string>  $jsonColumns
     */
    private function transformTable(string $table, array $stringColumns, array $jsonColumns, bool $encrypt): void
    {
        $columns = [...$stringColumns, ...$jsonColumns];

        DB::table($table)
            ->select(['id', ...$columns])
            ->orderBy('id')
            ->chunkById(100, function ($rows) use ($encrypt, $jsonColumns, $table): void {
                foreach ($rows as $row) {
                    $updates = [];

                    foreach (array_keys((array) $row) as $column) {
                        if ($column === 'id' || $row->{$column} === null) {
                            continue;
                        }

                        $context = $table.'.'.$row->id.'.'.$column;
                        $raw = (string) $row->{$column};
                        $transformed = $encrypt
                            ? $this->encrypt($raw, $context, in_array($column, $jsonColumns, true))
                            : $this->decrypt($raw, $context, in_array($column, $jsonColumns, true));

                        if ($transformed !== $raw) {
                            $updates[$column] = $transformed;
                        }
                    }

                    if ($updates !== []) {
                        DB::table($table)
                            ->where('id', $row->id)
                            ->update($updates);
                    }
                }
            });
    }

    private function encrypt(string $raw, string $context, bool $json): string
    {
        [$plaintext, $alreadyEncrypted] = $this->plaintext($raw, $context);
        $this->assertValidPlaintext($plaintext, $context, $json);

        return $alreadyEncrypted ? $raw : Crypt::encryptString($plaintext);
    }

    private function decrypt(string $raw, string $context, bool $json): string
    {
        [$plaintext] = $this->plaintext($raw, $context);
        $this->assertValidPlaintext($plaintext, $context, $json);

        return $plaintext;
    }

    /**
     * @return array{0:string,1:bool}
     */
    private function plaintext(string $raw, string $context): array
    {
        try {
            return [Crypt::decryptString($raw), true];
        } catch (DecryptException $exception) {
            if ($this->looksLikeCiphertext($raw)) {
                throw new \RuntimeException(
                    'Identity migration could not decrypt '.$context.'. Verify APP_KEY and APP_PREVIOUS_KEYS.',
                    previous: $exception,
                );
            }

            return [$raw, false];
        }
    }

    private function assertValidPlaintext(string $plaintext, string $context, bool $json): void
    {
        if ($json) {
            try {
                $decoded = json_decode($plaintext, true, 512, JSON_THROW_ON_ERROR);
            } catch (\JsonException $exception) {
                throw new \RuntimeException(
                    'Identity migration found invalid JSON at '.$context.'. No payload value was logged.',
                    previous: $exception,
                );
            }

            if (! is_array($decoded)) {
                throw new \RuntimeException('Identity migration expected an array payload at '.$context.'.');
            }

            return;
        }

        if (str_ends_with($context, '.date_of_birth')) {
            $validDate = preg_match('/^(\d{4})-(\d{2})-(\d{2})$/', $plaintext, $matches) === 1
                && checkdate((int) $matches[2], (int) $matches[3], (int) $matches[1]);

            if (! $validDate) {
                throw new \RuntimeException('Identity migration found an invalid birth date at '.$context.'.');
            }
        }

        if (str_ends_with($context, '.comparison_value') && ! is_numeric($plaintext)) {
            throw new \RuntimeException('Identity migration found an invalid comparison value at '.$context.'.');
        }
    }

    private function looksLikeCiphertext(string $value): bool
    {
        $decoded = base64_decode($value, true);
        if (! is_string($decoded)) {
            return false;
        }

        $payload = json_decode($decoded, true);

        return is_array($payload)
            && is_string($payload['iv'] ?? null)
            && is_string($payload['value'] ?? null)
            && is_string($payload['mac'] ?? null);
    }

    private function ensurePlaintextPinflUniqueIndex(): void
    {
        if (Schema::hasIndex('users', 'users_pinfl_unique')) {
            return;
        }

        Schema::table('users', static function (Blueprint $table): void {
            $table->unique('pinfl', 'users_pinfl_unique');
        });
    }

    private function dropPinflHashColumn(): void
    {
        if (! Schema::hasColumn('users', 'pinfl_hash')) {
            return;
        }

        if (Schema::hasIndex('users', 'users_pinfl_hash_unique')) {
            Schema::table('users', static function (Blueprint $table): void {
                $table->dropUnique('users_pinfl_hash_unique');
            });
        }

        Schema::table('users', static function (Blueprint $table): void {
            $table->dropColumn('pinfl_hash');
        });
    }
};
