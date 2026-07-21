<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('user_identity_verifications', static function (Blueprint $table): void {
            $table->id();
            $table->foreignId('user_id')->nullable()->constrained('users')->nullOnDelete();
            $table->string('provider', 32);
            $table->unsignedTinyInteger('status');
            $table->uuid('external_id')->unique();
            $table->string('provider_session_id', 191)->nullable();
            $table->string('result_code', 64)->nullable();
            $table->decimal('comparison_value', 5, 4)->nullable();
            $table->timestamp('requested_at')->nullable();
            $table->timestamp('completed_at')->nullable();
            $table->timestamp('failed_at')->nullable();
            $table->timestamp('consent_at')->nullable();
            $table->json('sdk_payload')->nullable();
            $table->json('profile_payload')->nullable();
            $table->json('provider_payload')->nullable();
            $table->timestamps();

            $table->index(['user_id', 'provider', 'status'], 'user_identity_verifications_user_provider_status_idx');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('user_identity_verifications');
    }
};
