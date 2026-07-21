<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('cash_payment_requests', static function (Blueprint $table): void {
            $table->id();

            $table->unsignedTinyInteger('scope_type');
            $table->unsignedBigInteger('scope_id');

            $table->foreignId('payer_id')->constrained('users')->cascadeOnDelete();
            $table->foreignId('receiver_id')->constrained('users')->cascadeOnDelete();
            $table->foreignId('confirmed_payment_id')->nullable()->constrained('obligation_payments')->nullOnDelete();

            $table->unsignedBigInteger('amount');
            $table->char('currency_code', 3)->default('UZS');
            $table->unsignedTinyInteger('status');
            $table->uuid('idempotency_key')->nullable();
            $table->string('failure_reason')->nullable();

            $table->timestamp('requested_at');
            $table->timestamp('confirmed_at')->nullable();
            $table->timestamp('cancelled_at')->nullable();
            $table->timestamp('disputed_at')->nullable();
            $table->timestamp('expires_at')->nullable();

            $table->timestamps();

            $table->unique(
                ['scope_type', 'scope_id', 'payer_id', 'receiver_id', 'idempotency_key'],
                'cash_payment_requests_scope_receiver_idempotency_unique'
            );
            $table->index(['scope_type', 'scope_id', 'payer_id', 'status'], 'cash_payment_requests_payer_status_index');
            $table->index(['scope_type', 'scope_id', 'receiver_id', 'status'], 'cash_payment_requests_receiver_status_index');
        });

        Schema::create('cash_payment_request_allocations', static function (Blueprint $table): void {
            $table->id();

            $table->foreignId('cash_payment_request_id')->constrained('cash_payment_requests')->cascadeOnDelete();
            $table->foreignId('obligation_id')->constrained('obligations')->cascadeOnDelete();
            $table->unsignedBigInteger('amount');

            $table->timestamps();

            $table->unique(['cash_payment_request_id', 'obligation_id'], 'cash_payment_request_allocations_unique');
            $table->index(['obligation_id'], 'cash_payment_request_allocations_obligation_index');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('cash_payment_request_allocations');
        Schema::dropIfExists('cash_payment_requests');
    }
};
