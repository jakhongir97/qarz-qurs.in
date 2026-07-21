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
        if (Schema::hasTable('user_balance_totals')) {
            return;
        }

        Schema::create('user_balance_totals', static function (Blueprint $table): void {
            $table->id();
            $table->foreignId('user_id')->constrained('users')->cascadeOnDelete();
            $table->string('balance_type', 16)->comment('pay|receive');
            $table->char('currency_code', 3);
            $table->unsignedBigInteger('amount_minor')->default(0);
            $table->timestamps();

            $table->unique(['user_id', 'balance_type', 'currency_code'], 'user_balance_totals_unique');
            $table->index(['user_id', 'balance_type'], 'user_balance_totals_user_type_idx');
        });
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        Schema::dropIfExists('user_balance_totals');
    }
};
