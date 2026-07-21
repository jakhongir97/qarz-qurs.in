<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('contact_links', static function (Blueprint $table): void {
            $table->string('source', 20)
                ->default('address_book')
                ->after('contact_user_id');
            $table->index(['owner_id', 'source'], 'contact_links_owner_source_idx');
        });

        DB::table('contact_invites')
            ->whereNotNull('accepted_user_id')
            ->select(['id', 'inviter_id', 'accepted_user_id'])
            ->orderBy('id')
            ->chunkById(500, static function ($invites): void {
                foreach ($invites as $invite) {
                    DB::table('contact_links')
                        ->where(static function ($query) use ($invite): void {
                            $query->where('owner_id', $invite->inviter_id)
                                ->where('contact_user_id', $invite->accepted_user_id);
                        })
                        ->orWhere(static function ($query) use ($invite): void {
                            $query->where('owner_id', $invite->accepted_user_id)
                                ->where('contact_user_id', $invite->inviter_id);
                        })
                        ->update(['source' => 'invite']);
                }
            });
    }

    public function down(): void
    {
        Schema::table('contact_links', static function (Blueprint $table): void {
            $table->dropIndex('contact_links_owner_source_idx');
            $table->dropColumn('source');
        });
    }
};
