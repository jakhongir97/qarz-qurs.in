<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        $hasDuplicateExpense = DB::table('expense_bundle_items')
            ->select('expense_id')
            ->groupBy('expense_id')
            ->havingRaw('COUNT(*) > 1')
            ->limit(1)
            ->exists();

        if ($hasDuplicateExpense) {
            throw new RuntimeException(
                'An expense is linked to multiple bundles. Resolve the financial-integrity conflict before migrating.'
            );
        }

        if (Schema::hasIndex('expense_bundle_items', 'expense_bundle_items_expense_id_unique')) {
            return;
        }

        if (Schema::hasIndex('expense_bundle_items', 'expense_bundle_items_expense_id_index')) {
            Schema::table('expense_bundle_items', static function (Blueprint $table): void {
                $table->dropIndex('expense_bundle_items_expense_id_index');
            });
        }

        Schema::table('expense_bundle_items', static function (Blueprint $table): void {
            $table->unique('expense_id', 'expense_bundle_items_expense_id_unique');
        });
    }

    public function down(): void
    {
        if (Schema::hasIndex('expense_bundle_items', 'expense_bundle_items_expense_id_unique')) {
            Schema::table('expense_bundle_items', static function (Blueprint $table): void {
                $table->dropUnique('expense_bundle_items_expense_id_unique');
            });
        }

        if (! Schema::hasIndex('expense_bundle_items', 'expense_bundle_items_expense_id_index')) {
            Schema::table('expense_bundle_items', static function (Blueprint $table): void {
                $table->index('expense_id', 'expense_bundle_items_expense_id_index');
            });
        }
    }
};
