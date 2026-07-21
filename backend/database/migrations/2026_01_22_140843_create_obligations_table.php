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
        Schema::create('obligations', static function (Blueprint $table): void {
            $table->id();

            // Scope ownership
            // scope_type: 1 = group, 2 = pair
            $table->unsignedTinyInteger('scope_type');
            $table->unsignedBigInteger('scope_id');

            // Source reference (expense/debt) without morph columns explosion in Eloquent
            $table->unsignedTinyInteger('source_type'); // ObligationSourceTypeEnum
            $table->unsignedBigInteger('source_id');

            $table->foreignId('creditor_id')->constrained('users')->cascadeOnDelete();
            $table->foreignId('debtor_id')->constrained('users')->cascadeOnDelete();

            $table->unsignedBigInteger('amount');      // minor units
            $table->char('currency_code', 3)->default('UZS');

            $table->unsignedTinyInteger('status'); // ObligationStatusEnum

            $table->timestamp('settled_at')->nullable();

            $table->timestamps();

            $table->index(['scope_type', 'scope_id', 'creditor_id', 'status']);
            $table->index(['scope_type', 'scope_id', 'debtor_id', 'status']);
            $table->index(['source_type', 'source_id']);
        });
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        Schema::dropIfExists('obligations');
    }
};
