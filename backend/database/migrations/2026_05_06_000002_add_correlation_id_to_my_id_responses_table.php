<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('my_id_responses', static function (Blueprint $table): void {
            $table->string('correlation_id', 191)->nullable()->after('id');
            $table->index('correlation_id', 'my_id_responses_correlation_id_idx');
        });
    }

    public function down(): void
    {
        Schema::table('my_id_responses', static function (Blueprint $table): void {
            $table->dropIndex('my_id_responses_correlation_id_idx');
            $table->dropColumn('correlation_id');
        });
    }
};
