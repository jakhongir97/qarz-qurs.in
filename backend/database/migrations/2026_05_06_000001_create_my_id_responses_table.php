<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('my_id_responses', static function (Blueprint $table): void {
            $table->id();
            $table->foreignId('user_id')->nullable()->constrained('users')->nullOnDelete();
            $table->foreignId('user_identity_verification_id')
                ->nullable()
                ->constrained('user_identity_verifications')
                ->nullOnDelete();
            $table->string('provider', 32)->default('myid');
            $table->string('response_type', 64);
            $table->string('endpoint', 191)->nullable();
            $table->unsignedSmallInteger('http_status')->nullable();
            $table->timestamp('received_at');
            $table->json('response_payload');
            $table->json('profile_payload')->nullable();
            $table->timestamps();

            $table->index(['user_id', 'response_type'], 'my_id_responses_user_type_idx');
            $table->index(['user_identity_verification_id'], 'my_id_responses_verification_idx');
            $table->index(['provider', 'received_at'], 'my_id_responses_provider_received_idx');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('my_id_responses');
    }
};
