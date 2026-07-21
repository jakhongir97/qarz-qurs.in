<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('payment_idempotencies', static function (Blueprint $table): void {
            $table->id();
            $table->foreignId('payer_id')->constrained('users')->cascadeOnDelete();
            $table->uuid('idempotency_key');
            $table->unsignedTinyInteger('scope_type');
            $table->unsignedBigInteger('scope_id');
            $table->char('request_fingerprint', 64);
            $table->json('request_payload');
            $table->json('response_payload')->nullable();
            $table->timestamps();

            $table->unique(['payer_id', 'idempotency_key'], 'payment_idempotencies_payer_key_unique');
            $table->index(['scope_type', 'scope_id', 'payer_id'], 'payment_idempotencies_scope_payer_index');
        });

        Schema::table('cash_payment_requests', static function (Blueprint $table): void {
            $table->index(['status', 'expires_at'], 'cash_payment_requests_status_expiry_index');
            $table->index(['status', 'requested_at'], 'cash_payment_requests_status_requested_index');
            $table->index(['payer_id', 'idempotency_key'], 'cash_payment_requests_payer_key_index');
        });
    }

    public function down(): void
    {
        Schema::table('cash_payment_requests', static function (Blueprint $table): void {
            $table->dropIndex('cash_payment_requests_status_expiry_index');
            $table->dropIndex('cash_payment_requests_status_requested_index');
            $table->dropIndex('cash_payment_requests_payer_key_index');
        });

        Schema::dropIfExists('payment_idempotencies');
    }
};
