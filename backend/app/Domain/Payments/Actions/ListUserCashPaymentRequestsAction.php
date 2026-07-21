<?php

declare(strict_types=1);

namespace App\Domain\Payments\Actions;

use App\Domain\Payments\Models\CashPaymentRequest;
use App\Domain\Payments\Support\ActiveCashPaymentRequestQuery;
use App\Domain\Payments\Support\CashPaymentRequestFormatter;
use Illuminate\Contracts\Pagination\LengthAwarePaginator;

final class ListUserCashPaymentRequestsAction
{
    /**
     * @return LengthAwarePaginator<int, array<string, mixed>>
     */
    public function execute(int $userId, int $perPage = 20): LengthAwarePaginator
    {
        $requests = CashPaymentRequest::query()
            ->where(static function ($query) use ($userId): void {
                $query->where('payer_id', $userId)
                    ->orWhere('receiver_id', $userId);
            })
            ->with('allocations.obligation')
            ->orderByDesc('requested_at')
            ->orderByDesc('id');

        ActiveCashPaymentRequestQuery::apply(
            $requests->getQuery(),
            now(),
            $requests->getModel()->getTable(),
        );

        return $requests
            ->paginate($perPage)
            ->through(static fn (CashPaymentRequest $request): array => CashPaymentRequestFormatter::format($request));
    }
}
