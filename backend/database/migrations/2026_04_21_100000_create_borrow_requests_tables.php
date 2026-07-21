<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('borrow_requests', static function (Blueprint $table): void {
            $table->id();
            $table->foreignId('pair_id')->constrained('pairs')->cascadeOnDelete();
            $table->foreignId('creator_id')->constrained('users')->cascadeOnDelete();
            $table->foreignId('borrower_id')->constrained('users')->cascadeOnDelete();
            $table->foreignId('lender_id')->constrained('users')->cascadeOnDelete();
            $table->string('title');
            $table->text('note')->nullable();
            $table->decimal('amount', 14, 2);
            $table->char('currency_code', 3)->default('UZS');
            $table->unsignedTinyInteger('status');
            $table->timestamp('accepted_at')->nullable();
            $table->timestamp('rejected_at')->nullable();
            $table->timestamp('funded_at')->nullable();
            $table->timestamp('settled_at')->nullable();
            $table->timestamps();

            $table->index(['pair_id', 'status'], 'borrow_requests_pair_status_idx');
            $table->index(['borrower_id', 'status'], 'borrow_requests_borrower_status_idx');
            $table->index(['lender_id', 'status'], 'borrow_requests_lender_status_idx');
        });

        Schema::create('borrow_request_disbursements', static function (Blueprint $table): void {
            $table->id();
            $table->foreignId('borrow_request_id')->constrained('borrow_requests')->cascadeOnDelete();
            $table->unsignedTinyInteger('method');
            $table->string('provider')->nullable();
            $table->unsignedTinyInteger('status');
            $table->string('provider_reference')->nullable();
            $table->text('failure_reason')->nullable();
            $table->foreignId('started_by_user_id')->constrained('users')->cascadeOnDelete();
            $table->foreignId('handed_over_by_user_id')->nullable()->constrained('users')->nullOnDelete();
            $table->foreignId('received_by_user_id')->nullable()->constrained('users')->nullOnDelete();
            $table->timestamp('started_at')->nullable();
            $table->timestamp('handed_over_at')->nullable();
            $table->timestamp('completed_at')->nullable();
            $table->timestamp('failed_at')->nullable();
            $table->timestamps();

            $table->index(['borrow_request_id', 'status'], 'borrow_request_disbursements_request_status_idx');
        });

        Schema::create('borrow_request_events', static function (Blueprint $table): void {
            $table->id();
            $table->foreignId('borrow_request_id')->constrained('borrow_requests')->cascadeOnDelete();
            $table->foreignId('actor_id')->nullable()->constrained('users')->nullOnDelete();
            $table->string('type', 100);
            $table->json('payload')->nullable();
            $table->timestamps();

            $table->index(['borrow_request_id', 'type'], 'borrow_request_events_request_type_idx');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('borrow_request_events');
        Schema::dropIfExists('borrow_request_disbursements');
        Schema::dropIfExists('borrow_requests');
    }
};
