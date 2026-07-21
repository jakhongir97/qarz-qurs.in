<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /**
     * Run the migrations.
     */
    public function up(): void
    {
        Schema::create('obligation_payments', static function (Blueprint $table): void {
            $table->id();

            // Scope ownership
            // scope_type: 1 = group, 2 = pair
            $table->unsignedTinyInteger('scope_type');
            $table->unsignedBigInteger('scope_id');

            $table->foreignId('payer_id')->constrained('users')->cascadeOnDelete();

            $table->unsignedBigInteger('amount'); // minor units
            $table->timestamp('paid_at');

            $table->uuid('idempotency_key')->nullable();

            $table->timestamps();

            $table->unique(
                ['scope_type', 'scope_id', 'payer_id', 'idempotency_key'],
                'obligation_payments_scope_idempotency_unique'
            );

            $table->index(['scope_type', 'scope_id', 'payer_id', 'paid_at']);
        });
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        Schema::dropIfExists('obligation_payments');
    }
};
