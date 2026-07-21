<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('cash_payment_requests', static function (Blueprint $table): void {
            $table->unsignedBigInteger('tender_amount')->nullable()->after('currency_code');
            $table->char('tender_currency_code', 3)->nullable()->after('tender_amount');
            $table->string('reviewed_fx_rate', 64)->nullable()->after('tender_currency_code');
        });
    }

    public function down(): void
    {
        Schema::table('cash_payment_requests', static function (Blueprint $table): void {
            $table->dropColumn(['tender_amount', 'tender_currency_code', 'reviewed_fx_rate']);
        });
    }
};
