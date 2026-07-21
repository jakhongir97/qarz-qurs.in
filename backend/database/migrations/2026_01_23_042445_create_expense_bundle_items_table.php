<?php

declare(strict_types=1);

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
        Schema::create('expense_bundle_items', function (Blueprint $table): void {
            $table->id();

            $table->foreignId('bundle_id')
                ->constrained('expense_bundles')
                ->cascadeOnDelete();

            $table->foreignId('expense_id')
                ->constrained('expenses')
                ->cascadeOnDelete();

            $table->timestamps();

            $table->unique(['bundle_id', 'expense_id']);
            $table->index(['bundle_id']);
            $table->index(['expense_id']);
        });
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        Schema::dropIfExists('expense_bundle_items');
    }
};
