<?php

declare(strict_types=1);

namespace App\Domain\Payments\Actions;

use App\Domain\Payments\Enums\CashPaymentRequestStatusEnum;
use App\Domain\Payments\Models\CashPaymentRequest;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;

final readonly class ExpireStaleCashPaymentRequestsAction
{
    public function execute(?int $timeoutMinutes = null, ?Carbon $at = null): int
    {
        $timeoutMinutes = max(
            $timeoutMinutes ?? (int) config('payments.cash_requests.expires_minutes', 1440),
            1
        );
        $at ??= now();
        $legacyCutoff = $at->copy()->subMinutes($timeoutMinutes);
        $expiredCount = 0;
        $batchSize = 500;

        do {
            $batchCount = DB::transaction(function () use ($at, $legacyCutoff, $batchSize): int {
                /** @var \Illuminate\Database\Eloquent\Collection<int, CashPaymentRequest> $requests */
                $requests = CashPaymentRequest::query()
                    ->where('status', CashPaymentRequestStatusEnum::PENDING->value)
                    ->where(static function ($query) use ($at, $legacyCutoff): void {
                        $query->where('expires_at', '<=', $at)
                            ->orWhere(static function ($legacy) use ($legacyCutoff): void {
                                $legacy->whereNull('expires_at')
                                    ->where('requested_at', '<=', $legacyCutoff);
                            });
                    })
                    ->orderBy('id')
                    ->limit($batchSize)
                    ->lockForUpdate()
                    ->get();

                foreach ($requests as $request) {
                    $request->status = CashPaymentRequestStatusEnum::EXPIRED;
                    if ($request->failure_reason === null) {
                        $request->failure_reason = 'Cash payment request expired before receiver confirmation.';
                    }
                    $request->save();
                }

                return $requests->count();
            }, 3);

            $expiredCount += $batchCount;
        } while ($batchCount === $batchSize);

        return $expiredCount;
    }
}
