<?php

declare(strict_types=1);

namespace Tests\Feature\Database;

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;
use Tests\TestCase;

final class HardeningMigrationRoundTripTest extends TestCase
{
    public function test_hardening_migrations_restore_the_prior_schema_and_reapply_cleanly(): void
    {
        $connection = 'hardening-migration-contract';
        $originalConnection = DB::getDefaultConnection();
        $sqlite = config('database.connections.sqlite');
        $sqlite['database'] = ':memory:';
        config()->set('database.connections.'.$connection, $sqlite);
        DB::setDefaultConnection($connection);
        Schema::clearResolvedInstance('db.schema');

        $historicalBundleMigration = $this->migration('2026_01_23_042445_create_expense_bundle_items_table.php');
        $historicalConsolidationMigration = $this->migration('2026_05_03_000000_create_obligation_consolidation_proposals_tables.php');
        $bundleMigration = $this->migration('2026_07_21_000002_enforce_exclusive_expense_bundle_items.php');
        $consolidationMigration = $this->migration('2026_07_21_000004_harden_obligation_consolidation_reservations.php');

        try {
            $historicalBundleMigration->up();
            $historicalConsolidationMigration->up();

            $this->assertFalse(Schema::hasIndex('expense_bundle_items', 'expense_bundle_items_expense_id_unique'));
            $this->assertTrue(Schema::hasIndex('expense_bundle_items', 'expense_bundle_items_expense_id_index'));
            $this->assertFalse(Schema::hasColumn('obligation_consolidation_proposals', 'expires_at'));
            $this->assertFalse(Schema::hasIndex('obligation_consolidation_proposals', 'consolidation_status_expiry_index'));
            $this->assertFalse(Schema::hasColumn('obligation_consolidation_items', 'active_obligation_id'));
            $this->assertFalse(Schema::hasIndex('obligation_consolidation_items', 'consolidation_items_active_obligation_unique'));

            $bundleMigration->up();
            $consolidationMigration->up();

            $this->assertTrue(Schema::hasIndex('expense_bundle_items', 'expense_bundle_items_expense_id_unique'));
            $this->assertFalse(Schema::hasIndex('expense_bundle_items', 'expense_bundle_items_expense_id_index'));
            $this->assertTrue(Schema::hasColumn('obligation_consolidation_proposals', 'expires_at'));
            $this->assertTrue(Schema::hasIndex('obligation_consolidation_proposals', 'consolidation_status_expiry_index'));
            $this->assertTrue(Schema::hasColumn('obligation_consolidation_items', 'active_obligation_id'));
            $this->assertTrue(Schema::hasIndex('obligation_consolidation_items', 'consolidation_items_active_obligation_unique'));

            $consolidationMigration->down();
            $bundleMigration->down();

            $this->assertFalse(Schema::hasIndex('expense_bundle_items', 'expense_bundle_items_expense_id_unique'));
            $this->assertTrue(Schema::hasIndex('expense_bundle_items', 'expense_bundle_items_expense_id_index'));
            $this->assertFalse(Schema::hasColumn('obligation_consolidation_proposals', 'expires_at'));
            $this->assertFalse(Schema::hasIndex('obligation_consolidation_proposals', 'consolidation_status_expiry_index'));
            $this->assertFalse(Schema::hasColumn('obligation_consolidation_items', 'active_obligation_id'));
            $this->assertFalse(Schema::hasIndex('obligation_consolidation_items', 'consolidation_items_active_obligation_unique'));
        } finally {
            DB::setDefaultConnection($originalConnection);
            Schema::clearResolvedInstance('db.schema');
            DB::purge($connection);
        }
    }

    private function migration(string $filename): Migration
    {
        $migration = require database_path('migrations/'.$filename);
        $this->assertInstanceOf(Migration::class, $migration);

        return $migration;
    }
}
