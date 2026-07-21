<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('obligation_acceptance_snapshots', static function (Blueprint $table): void {
            $table->id();

            $table->unsignedTinyInteger('scope_type');
            $table->unsignedBigInteger('scope_id');
            $table->unsignedTinyInteger('source_type');
            $table->unsignedBigInteger('source_id');

            $table->foreignId('participant_user_id')->constrained('users')->cascadeOnDelete();
            $table->foreignId('accepted_by_user_id')->constrained('users')->cascadeOnDelete();

            $table->string('document_version', 32);
            $table->string('document_title');
            $table->text('acceptance_text');
            $table->json('document_payload');
            $table->char('document_hash', 64);

            $table->timestamp('accepted_at');
            $table->string('ip_address', 45)->nullable();
            $table->text('user_agent')->nullable();
            $table->string('device_id')->nullable();
            $table->string('app_version', 50)->nullable();
            $table->string('locale', 12)->nullable();

            $table->timestamps();

            $table->unique(
                ['source_type', 'source_id', 'participant_user_id'],
                'obligation_acceptance_source_user_unique'
            );
            $table->index(['scope_type', 'scope_id', 'participant_user_id'], 'obligation_acceptance_scope_user_index');
            $table->index(['document_hash'], 'obligation_acceptance_hash_index');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('obligation_acceptance_snapshots');
    }
};
