<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('phone_otp_challenges', static function (Blueprint $table): void {
            $table->id();
            $table->foreignId('user_id')->nullable()->constrained('users')->nullOnDelete();
            $table->string('phone', 32);
            $table->string('otp_hash');
            $table->string('confirmation_token_hash', 64)->nullable()->unique();
            $table->timestamp('expires_at');
            $table->timestamp('verified_at')->nullable();
            $table->unsignedTinyInteger('attempts')->default(0);
            $table->timestamps();

            $table->index(['phone', 'verified_at', 'expires_at'], 'phone_otp_challenges_lookup_idx');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('phone_otp_challenges');
    }
};
