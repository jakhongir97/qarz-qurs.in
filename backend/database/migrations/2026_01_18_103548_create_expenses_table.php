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
        Schema::create('expenses', function (Blueprint $table) {
            $table->id();

            // scope: 1 = GROUP, 2 = PAIR
            // scope_id points to groups.id when scope_type=1, or pairs.id when scope_type=2
            $table->unsignedTinyInteger('scope_type');
            $table->unsignedBigInteger('scope_id');

            $table->foreignId('creator_id')->constrained('users')->restrictOnDelete();

            $table->foreignId('paid_by_user_id')
                ->nullable()
                ->constrained('users')
                ->nullOnDelete();

            $table->foreignId('bundle_id')
                ->nullable()
                ->constrained('expense_bundles')
                ->nullOnDelete();

            $table->string('title');
            $table->text('note')->nullable();
            $table->string('period')->nullable();
            $table->date('due_date')->nullable();
            $table->boolean('legalization_requested')
                ->default(true)
                ->comment('Whether this expense requires legal evidence terms.');
            $table->char('currency_code', 3)->default('UZS');
            $table->unsignedBigInteger('planned_amount')->default(0);

            $table->unsignedTinyInteger('status')->default(1);

            // 1 = EQUAL, 2 = CUSTOM
            $table->unsignedTinyInteger('split_type')->default(1);

            $table->unsignedBigInteger('total_paid')->default(0);
            $table->timestamp('finalized_at')->nullable();
            $table->timestamp('settled_at')->nullable();

            $table->timestamps();

            $table->index(['scope_type', 'scope_id', 'status']);
            $table->index(['scope_type', 'scope_id', 'created_at']);
        });
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        Schema::dropIfExists('expenses');
    }
};
