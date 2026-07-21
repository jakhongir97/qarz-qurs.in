<?php

declare(strict_types=1);

namespace App\Domain\Obligations\Actions;

use App\Domain\Obligations\Enums\ObligationStatusEnum;
use App\Domain\Obligations\Models\Obligation;
use App\Domain\Obligations\Models\ObligationPaymentAllocation;
use Illuminate\Support\Carbon;

final class RecalculateObligationStateAction
{
    public function execute(Obligation $obligation): Obligation
    {
        // Source of truth: allocations sum
        $paidTotal = (int) ObligationPaymentAllocation::query()
            ->where('obligation_id', $obligation->id)
            ->sum('amount');

        $amount = (int) $obligation->amount;

        // Clamp just in case (should never exceed due to validations)
        if ($paidTotal > $amount) {
            $paidTotal = $amount;
        }

        if ($paidTotal >= $amount) {
            $obligation->status = ObligationStatusEnum::SETTLED;
            $obligation->settled_at ??= Carbon::now();
        } else {
            // Keep non-settled obligations OPEN.
            $obligation->status = ObligationStatusEnum::OPEN;
            $obligation->settled_at = null;
        }

        $obligation->save();

        return $obligation;
    }
}
