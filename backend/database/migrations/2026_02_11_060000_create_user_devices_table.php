<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('user_devices', function (Blueprint $table): void {
            $table->id();
            $table->foreignId('user_id')->constrained('users')->cascadeOnDelete();
            $table->string('platform', 16)->default('ios');
            $table->string('device_token', 255)->unique();
            $table->string('app_env', 16)->default('production');
            $table->boolean('is_active')->default(true);
            $table->timestamp('last_seen_at')->nullable();
            $table->timestamps();

            $table->index(['user_id', 'platform', 'is_active'], 'user_devices_user_platform_active_idx');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('user_devices');
    }
};
