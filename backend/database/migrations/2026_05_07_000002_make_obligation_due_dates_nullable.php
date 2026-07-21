<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;

return new class extends Migration
{
    public function up(): void
    {
        $driver = DB::getDriverName();

        if (in_array($driver, ['mysql', 'mariadb'], true)) {
            DB::statement('ALTER TABLE debts MODIFY due_date DATE NULL');
            DB::statement('ALTER TABLE expenses MODIFY due_date DATE NULL');

            return;
        }

        if ($driver === 'pgsql') {
            DB::statement('ALTER TABLE debts ALTER COLUMN due_date DROP NOT NULL');
            DB::statement('ALTER TABLE expenses ALTER COLUMN due_date DROP NOT NULL');
        }
    }

    public function down(): void
    {
        $driver = DB::getDriverName();

        if (in_array($driver, ['mysql', 'mariadb'], true)) {
            DB::statement('UPDATE debts SET due_date = CURRENT_DATE WHERE due_date IS NULL');
            DB::statement('UPDATE expenses SET due_date = CURRENT_DATE WHERE due_date IS NULL');
            DB::statement('ALTER TABLE debts MODIFY due_date DATE NOT NULL');
            DB::statement('ALTER TABLE expenses MODIFY due_date DATE NOT NULL');

            return;
        }

        if ($driver === 'pgsql') {
            DB::statement('UPDATE debts SET due_date = CURRENT_DATE WHERE due_date IS NULL');
            DB::statement('UPDATE expenses SET due_date = CURRENT_DATE WHERE due_date IS NULL');
            DB::statement('ALTER TABLE debts ALTER COLUMN due_date SET NOT NULL');
            DB::statement('ALTER TABLE expenses ALTER COLUMN due_date SET NOT NULL');
        }
    }
};
