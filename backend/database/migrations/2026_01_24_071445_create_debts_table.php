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
        Schema::create('debts', function (Blueprint $table) {
            $table->id();
            // scope: 1 = GROUP, 2 = PAIR
            // scope_id points to groups.id when scope_type=1, or pairs.id when scope_type=2
            $table->unsignedTinyInteger('scope_type');
            $table->unsignedBigInteger('scope_id');
            $table->foreignId('creator_id')->constrained('users')->cascadeOnDelete()
                ->comment('User who created the debt');
            $table->foreignId('borrower_id')->constrained('users')->cascadeOnDelete()
                ->comment('User who receives money from members');

            $table->unsignedTinyInteger('mode')
                ->comment('DebtModeEnum: COLLECT_ONLY (1) = collect and keep, REPAY_EXACT (2) = collect and repay exact');
            $table->char('currency_code', 3)->default('UZS')
                ->comment('Debt currency (ISO 4217)');

            $table->string('title')
                ->comment('Debt title');
            $table->text('note')->nullable()
                ->comment('Optional note or description');
            $table->string('period')->nullable()
                ->comment('Optional user-facing debt period or term label');
            $table->date('due_date')
                ->nullable()
                ->comment('Optional due date for overdue buckets and evidence readiness');
            $table->boolean('legalization_requested')
                ->default(true)
                ->comment('Whether this debt requires legal evidence terms');

            $table->unsignedTinyInteger('split_type')
                ->comment('SplitTypeEnum: EQUAL or CUSTOM');
            $table->unsignedTinyInteger('status')
                ->comment('DebtStatusEnum: lifecycle status of the debt');

            $table->decimal('finalized_amount', 12, 2)->nullable()
                ->comment('Total amount actually collected from members');
            $table->timestamp('finalized_at')->nullable()
                ->comment('Timestamp when funding was finalized');

            $table->timestamp('settled_at')->nullable();

            $table->timestamps();

            $table->index(['scope_type', 'scope_id', 'status']);
        });
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        Schema::dropIfExists('debts');
    }
};
