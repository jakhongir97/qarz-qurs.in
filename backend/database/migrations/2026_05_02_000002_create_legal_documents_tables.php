<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('legal_documents', static function (Blueprint $table): void {
            $table->id();
            $table->string('code', 64)->unique();
            $table->string('type', 64);
            $table->string('title');
            $table->text('description')->nullable();
            $table->timestamps();
        });

        Schema::create('legal_document_versions', static function (Blueprint $table): void {
            $table->id();
            $table->foreignId('legal_document_id')->constrained('legal_documents')->cascadeOnDelete();
            $table->string('version', 64);
            $table->string('title');
            $table->json('summary')->nullable();
            $table->string('acceptance_text')->nullable();
            $table->string('body_format', 32)->default('markdown');
            $table->longText('body');
            $table->string('content_hash', 64);
            $table->boolean('is_current')->default(false);
            $table->boolean('requires_reacceptance')->default(true);
            $table->timestamp('effective_at')->nullable();
            $table->timestamp('published_at')->nullable();
            $table->timestamps();

            $table->unique(['legal_document_id', 'version'], 'legal_document_versions_document_version_unique');
            $table->index(['legal_document_id', 'is_current'], 'legal_document_versions_current_idx');
        });

        Schema::create('legal_acceptances', static function (Blueprint $table): void {
            $table->id();
            $table->foreignId('user_id')->nullable()->constrained('users')->nullOnDelete();
            $table->foreignId('user_identity_verification_id')
                ->nullable()
                ->constrained('user_identity_verifications')
                ->nullOnDelete();
            $table->foreignId('legal_document_version_id')
                ->constrained('legal_document_versions')
                ->restrictOnDelete();
            $table->string('context', 64);
            $table->timestamp('accepted_at');
            $table->string('ip_address', 45)->nullable();
            $table->text('user_agent')->nullable();
            $table->string('device_id', 191)->nullable();
            $table->string('app_version', 64)->nullable();
            $table->string('locale', 16)->nullable();
            $table->string('content_hash', 64);
            $table->json('metadata')->nullable();
            $table->timestamps();

            $table->index(['user_id', 'legal_document_version_id'], 'legal_acceptances_user_version_idx');
            $table->index(['user_identity_verification_id'], 'legal_acceptances_verification_idx');
            $table->index(['context', 'accepted_at'], 'legal_acceptances_context_accepted_idx');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('legal_acceptances');
        Schema::dropIfExists('legal_document_versions');
        Schema::dropIfExists('legal_documents');
    }
};
