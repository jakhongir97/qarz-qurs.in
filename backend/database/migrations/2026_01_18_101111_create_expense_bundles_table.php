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
        Schema::create('expense_bundles', function (Blueprint $table) {
            $table->id();
            $table->unsignedBigInteger('group_id');
            $table->unsignedBigInteger('creator_id');
            $table->string('title');
            $table->text('note')->nullable();

            // 1 = DRAFT, 2 = FINALIZED, 3 = CLOSED
            $table->unsignedTinyInteger('status')->default(1);
            $table->timestamp('finalized_at')->nullable();
            $table->timestamp('settled_at')->nullable();
            $table->timestamps();

            $table->foreign('group_id')
                ->references('id')
                ->on('groups')
                ->cascadeOnDelete();

            $table->foreign('creator_id')
                ->references('id')
                ->on('users')
                ->cascadeOnDelete();

            $table->index(['group_id']);
            $table->index(['creator_id']);
        });
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        Schema::dropIfExists('expense_bundles');
    }
};
