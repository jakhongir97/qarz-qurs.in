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
        Schema::create('debt_participants', function (Blueprint $table) {
            $table->id();

            $table->foreignId('debt_id')->constrained('debts')->cascadeOnDelete();
            $table->foreignId('user_id')->constrained('users')->cascadeOnDelete();

            $table->decimal('planned_amount', 12, 2);
            $table->unsignedTinyInteger('status'); // DebtParticipantStatusEnum

            $table->timestamps();

            $table->unique(['debt_id', 'user_id']);
            $table->index(['debt_id', 'status']);
        });
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        Schema::dropIfExists('debt_participants');
    }
};
