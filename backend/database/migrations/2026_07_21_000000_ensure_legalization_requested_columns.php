<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        if (! Schema::hasColumn('debts', 'legalization_requested')) {
            Schema::table('debts', static function (Blueprint $table): void {
                $table->boolean('legalization_requested')
                    ->default(false)
                    ->after('due_date')
                    ->comment('Whether creator requested stronger legal evidence mode for this debt.');
            });
        }

        if (! Schema::hasColumn('expenses', 'legalization_requested')) {
            Schema::table('expenses', static function (Blueprint $table): void {
                $table->boolean('legalization_requested')
                    ->default(false)
                    ->after('due_date')
                    ->comment('Whether creator requested stronger legal evidence mode for this expense.');
            });
        }
    }

    public function down(): void
    {
        // ponytail: Keep this compatibility migration irreversible; the app requires
        // these columns and cannot know whether main or dev originally created them.
    }
};
