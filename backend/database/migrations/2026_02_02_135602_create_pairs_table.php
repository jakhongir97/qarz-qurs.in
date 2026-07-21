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
        Schema::create('pairs', function (Blueprint $table) {
            $table->id();

            // Always store users in sorted order (min/max)
            $table->unsignedBigInteger('user_min_id');
            $table->unsignedBigInteger('user_max_id');

            $table->timestamps();

            // One unique pair per two users
            $table->unique(['user_min_id', 'user_max_id']);

            // Foreign keys
            $table->foreign('user_min_id')
                ->references('id')
                ->on('users')
                ->cascadeOnDelete();

            $table->foreign('user_max_id')
                ->references('id')
                ->on('users')
                ->cascadeOnDelete();
        });
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        Schema::dropIfExists('pairs');
    }
};
