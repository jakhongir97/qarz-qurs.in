<?php

use App\Domain\ObligationConsolidations\Enums\ObligationConsolidationStatusEnum;
use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        if (! Schema::hasColumn('obligation_consolidation_proposals', 'expires_at')) {
            Schema::table('obligation_consolidation_proposals', static function (Blueprint $table): void {
                $table->timestamp('expires_at')->nullable();
            });
        }

        if (! Schema::hasColumn('obligation_consolidation_items', 'active_obligation_id')) {
            Schema::table('obligation_consolidation_items', static function (Blueprint $table): void {
                $table->unsignedBigInteger('active_obligation_id')->nullable();
            });
        }

        $timeoutHours = max(1, (int) config('obligations.consolidation.pending_timeout_hours', 72));
        DB::table('obligation_consolidation_proposals')
            ->where('status', ObligationConsolidationStatusEnum::PENDING->value)
            ->whereNull('expires_at')
            ->orderBy('id')
            ->chunkById(500, static function ($proposals) use ($timeoutHours): void {
                foreach ($proposals as $proposal) {
                    DB::table('obligation_consolidation_proposals')
                        ->where('id', $proposal->id)
                        ->update([
                            'expires_at' => Carbon::parse($proposal->created_at)->addHours($timeoutHours),
                        ]);
                }
            });

        $duplicatePending = DB::table('obligation_consolidation_items as items')
            ->join('obligation_consolidation_proposals as proposals', 'proposals.id', '=', 'items.proposal_id')
            ->where('proposals.status', ObligationConsolidationStatusEnum::PENDING->value)
            ->select('items.obligation_id')
            ->groupBy('items.obligation_id')
            ->havingRaw('COUNT(*) > 1')
            ->limit(1)
            ->exists();

        if ($duplicatePending) {
            throw new RuntimeException(
                'An obligation has multiple pending consolidation proposals. Resolve them before migrating.'
            );
        }

        DB::table('obligation_consolidation_proposals')
            ->where('status', ObligationConsolidationStatusEnum::PENDING->value)
            ->orderBy('id')
            ->pluck('id')
            ->each(static function (int $proposalId): void {
                DB::table('obligation_consolidation_items')
                    ->where('proposal_id', $proposalId)
                    ->update(['active_obligation_id' => DB::raw('obligation_id')]);
            });

        if (! Schema::hasIndex('obligation_consolidation_items', 'consolidation_items_active_obligation_unique')) {
            Schema::table('obligation_consolidation_items', static function (Blueprint $table): void {
                $table->unique('active_obligation_id', 'consolidation_items_active_obligation_unique');
            });
        }

        if (! Schema::hasIndex('obligation_consolidation_proposals', 'consolidation_status_expiry_index')) {
            Schema::table('obligation_consolidation_proposals', static function (Blueprint $table): void {
                $table->index(['status', 'expires_at'], 'consolidation_status_expiry_index');
            });
        }
    }

    public function down(): void
    {
        if (Schema::hasIndex('obligation_consolidation_items', 'consolidation_items_active_obligation_unique')) {
            Schema::table('obligation_consolidation_items', static function (Blueprint $table): void {
                $table->dropUnique('consolidation_items_active_obligation_unique');
            });
        }

        if (Schema::hasColumn('obligation_consolidation_items', 'active_obligation_id')) {
            Schema::table('obligation_consolidation_items', static function (Blueprint $table): void {
                $table->dropColumn('active_obligation_id');
            });
        }

        if (Schema::hasIndex('obligation_consolidation_proposals', 'consolidation_status_expiry_index')) {
            Schema::table('obligation_consolidation_proposals', static function (Blueprint $table): void {
                $table->dropIndex('consolidation_status_expiry_index');
            });
        }

        if (Schema::hasColumn('obligation_consolidation_proposals', 'expires_at')) {
            Schema::table('obligation_consolidation_proposals', static function (Blueprint $table): void {
                $table->dropColumn('expires_at');
            });
        }
    }
};
