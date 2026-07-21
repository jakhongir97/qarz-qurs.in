<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('legal_documents', static function (Blueprint $table): void {
            $table->string('active_slot', 64)
                ->nullable()
                ->unique()
                ->after('description');
        });
    }

    public function down(): void
    {
        Schema::table('legal_documents', static function (Blueprint $table): void {
            $table->dropUnique(['active_slot']);
            $table->dropColumn('active_slot');
        });
    }
};
