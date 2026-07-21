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
        Schema::create('users', function (Blueprint $table) {
            $table->id();
            $table->string('phone')->nullable()->unique();
            $table->string('first_name', 100)->nullable();
            $table->string('last_name', 100)->nullable();
            $table->string('middle_name', 100)->nullable();
            $table->string('role')->default('user');
            $table->unsignedTinyInteger('status')->default(1)->comment('1=active, 2=blocked, 3=suspended, 4=deleted');
            $table->unsignedTinyInteger('identification_status')
                ->default(1)
                ->comment('1=unverified, 2=verified');
            $table->string('identification_provider', 32)->nullable();
            $table->string('pinfl', 32)->nullable();
            $table->date('date_of_birth')->nullable();
            $table->string('gender', 32)->nullable();
            $table->timestamp('identified_at')->nullable();
            $table->json('identity_profile')->nullable();
            $table->softDeletes();
            $table->timestamps();

            $table->index(['identification_status'], 'users_identification_status_idx');
            $table->unique(['pinfl'], 'users_pinfl_unique');
        });
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        Schema::dropIfExists('users');
    }
};
