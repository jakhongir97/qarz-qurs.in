<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('user_identity_verifications', static function (Blueprint $table): void {
            $table->char('completion_token_hash', 64)->nullable()->unique()->after('external_id');
            $table->timestamp('completion_token_expires_at')->nullable()->after('completion_token_hash');
            $table->index('completion_token_expires_at', 'user_identity_verifications_completion_expiry_idx');
        });
    }

    public function down(): void
    {
        Schema::table('user_identity_verifications', static function (Blueprint $table): void {
            $table->dropIndex('user_identity_verifications_completion_expiry_idx');
            $table->dropUnique(['completion_token_hash']);
            $table->dropColumn(['completion_token_hash', 'completion_token_expires_at']);
        });
    }
};
