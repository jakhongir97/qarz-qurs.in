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
        Schema::create('obligation_payment_allocations', static function (Blueprint $table): void {
            $table->id();

            $table->foreignId('payment_id')->constrained('obligation_payments')->cascadeOnDelete();
            $table->foreignId('obligation_id')->constrained('obligations')->cascadeOnDelete();

            $table->unsignedBigInteger('amount'); // minor units

            $table->timestamps();

            $table->unique(['payment_id', 'obligation_id']);
            $table->index(['obligation_id']);
        });
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        Schema::dropIfExists('obligation_payment_allocations');
    }
};
