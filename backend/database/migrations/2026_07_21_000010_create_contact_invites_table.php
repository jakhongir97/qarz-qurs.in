<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('contact_invites', static function (Blueprint $table): void {
            $table->id();
            $table->foreignId('inviter_id')->constrained('users')->cascadeOnDelete();
            $table->string('invited_phone', 16);
            $table->char('token_hash', 64)->unique();
            $table->foreignId('accepted_user_id')->nullable()->constrained('users')->nullOnDelete();
            $table->timestamp('expires_at')->index();
            $table->timestamp('accepted_at')->nullable();
            $table->timestamps();

            $table->index(['inviter_id', 'invited_phone'], 'contact_invites_inviter_phone_idx');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('contact_invites');
    }
};
