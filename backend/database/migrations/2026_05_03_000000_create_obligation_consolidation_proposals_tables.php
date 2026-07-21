<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('obligation_consolidation_proposals', static function (Blueprint $table): void {
            $table->id();
            $table->foreignId('pair_id')->constrained('pairs')->cascadeOnDelete();
            $table->foreignId('requester_id')->constrained('users')->cascadeOnDelete();
            $table->foreignId('reviewer_id')->constrained('users')->cascadeOnDelete();
            $table->foreignId('debtor_id')->constrained('users')->cascadeOnDelete();
            $table->foreignId('creditor_id')->constrained('users')->cascadeOnDelete();
            $table->foreignId('accepted_by_user_id')->nullable()->constrained('users')->nullOnDelete();
            $table->foreignId('rejected_by_user_id')->nullable()->constrained('users')->nullOnDelete();
            $table->foreignId('applied_obligation_id')->nullable()->constrained('obligations')->nullOnDelete();

            $table->unsignedTinyInteger('status');
            $table->string('title');
            $table->string('period')->nullable();
            $table->date('due_date')->nullable();
            $table->char('target_currency_code', 3);
            $table->unsignedBigInteger('target_amount');
            $table->json('source_totals');
            $table->json('document_payload');
            $table->char('document_hash', 64);
            $table->text('acceptance_text');
            $table->text('rejection_reason')->nullable();
            $table->timestamp('accepted_at')->nullable();
            $table->timestamp('rejected_at')->nullable();
            $table->timestamps();

            $table->index(['pair_id', 'status'], 'consolidation_pair_status_index');
            $table->index(['requester_id', 'status'], 'consolidation_requester_status_index');
            $table->index(['reviewer_id', 'status'], 'consolidation_reviewer_status_index');
            $table->index(['debtor_id', 'creditor_id', 'status'], 'consolidation_direction_status_index');
        });

        Schema::create('obligation_consolidation_items', static function (Blueprint $table): void {
            $table->id();
            $table->foreignId('proposal_id')
                ->constrained('obligation_consolidation_proposals')
                ->cascadeOnDelete();
            $table->foreignId('obligation_id')->constrained('obligations')->restrictOnDelete();

            $table->unsignedTinyInteger('source_type');
            $table->unsignedBigInteger('source_id');
            $table->string('source_title')->nullable();
            $table->string('source_period')->nullable();
            $table->date('source_due_date')->nullable();
            $table->char('original_currency_code', 3);
            $table->unsignedBigInteger('original_amount');
            $table->unsignedBigInteger('remaining_amount');
            $table->unsignedBigInteger('converted_amount');
            $table->string('fx_rate', 32);
            $table->json('item_payload');
            $table->timestamps();

            $table->unique(['proposal_id', 'obligation_id'], 'consolidation_items_proposal_obligation_unique');
            $table->index(['obligation_id'], 'consolidation_items_obligation_index');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('obligation_consolidation_items');
        Schema::dropIfExists('obligation_consolidation_proposals');
    }
};
