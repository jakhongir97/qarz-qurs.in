<?php

declare(strict_types=1);

namespace App\Domain\BorrowRequests\Actions;

use App\Domain\BorrowRequests\Enums\BorrowRequestDisbursementMethodEnum;
use App\Domain\BorrowRequests\Enums\BorrowRequestDisbursementStatusEnum;
use App\Domain\BorrowRequests\Enums\BorrowRequestStatusEnum;
use App\Domain\BorrowRequests\Models\BorrowRequest;
use App\Domain\BorrowRequests\Models\BorrowRequestDisbursement;
use App\Domain\Shared\Actions\BroadcastScopeUpdateAction;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use Illuminate\Support\Facades\DB;

final readonly class ExpireStaleCashHandoversAction
{
    public function __construct(
        private RecordBorrowRequestEventAction $recordEvent,
        private BroadcastScopeUpdateAction $broadcastScopeUpdate,
    ) {
    }

    /**
     * @return array{expired_count:int, borrow_request_ids:array<int,int>}
     */
    public function execute(int $timeoutHours): array
    {
        $timeoutHours = max(1, $timeoutHours);
        $cutoff = now()->subHours($timeoutHours);
        $expiredBorrowRequestIds = [];

        BorrowRequestDisbursement::query()
            ->where('method', BorrowRequestDisbursementMethodEnum::CASH->value)
            ->where('status', BorrowRequestDisbursementStatusEnum::CASH_HANDED_OVER->value)
            ->whereNotNull('handed_over_at')
            ->where('handed_over_at', '<=', $cutoff)
            ->orderBy('id')
            ->get(['id', 'borrow_request_id'])
            ->each(function (BorrowRequestDisbursement $candidate) use ($timeoutHours, &$expiredBorrowRequestIds): void {
                /** @var BorrowRequest|null $expired */
                $expired = DB::transaction(function () use ($candidate, $timeoutHours): ?BorrowRequest {
                    // All borrow transitions lock the parent request before any disbursement row.
                    /** @var BorrowRequest|null $borrowRequest */
                    $borrowRequest = BorrowRequest::query()
                        ->lockForUpdate()
                        ->find((int) $candidate->borrow_request_id);

                    if (! $borrowRequest instanceof BorrowRequest
                        || $borrowRequest->status !== BorrowRequestStatusEnum::DISBURSEMENT_IN_PROGRESS) {
                        return null;
                    }

                    /** @var BorrowRequestDisbursement|null $disbursement */
                    $disbursement = BorrowRequestDisbursement::query()
                        ->where('borrow_request_id', (int) $borrowRequest->id)
                        ->lockForUpdate()
                        ->find((int) $candidate->id);

                    if (! $disbursement instanceof BorrowRequestDisbursement
                        || $disbursement->status !== BorrowRequestDisbursementStatusEnum::CASH_HANDED_OVER
                        || $disbursement->method !== BorrowRequestDisbursementMethodEnum::CASH) {
                        return null;
                    }

                    $latestDisbursementId = BorrowRequestDisbursement::query()
                        ->where('borrow_request_id', (int) $borrowRequest->id)
                        ->orderByDesc('id')
                        ->lockForUpdate()
                        ->value('id');

                    if ((int) $latestDisbursementId !== (int) $disbursement->id) {
                        return null;
                    }

                    $disbursement->status = BorrowRequestDisbursementStatusEnum::DISPUTED;
                    $disbursement->failure_reason = 'Cash receipt confirmation timed out after ' . $timeoutHours . ' hours.';
                    $disbursement->failed_at = now();
                    $disbursement->save();

                    $borrowRequest->status = BorrowRequestStatusEnum::DISPUTED;
                    $borrowRequest->save();

                    $this->recordEvent->execute(
                        borrowRequestId: (int) $borrowRequest->id,
                        actorId: null,
                        type: 'borrow_request.cash_receipt_timed_out',
                        payload: [
                            'disbursement_id' => (int) $disbursement->id,
                            'timeout_hours' => $timeoutHours,
                            'status' => (int) $borrowRequest->status->value,
                            'disbursement_status' => (int) $disbursement->status->value,
                        ],
                    );

                    return $borrowRequest;
                }, 3);

                if (! $expired instanceof BorrowRequest) {
                    return;
                }

                $expiredBorrowRequestIds[] = (int) $expired->id;

                $this->broadcastScopeUpdate->execute(
                    scopeType: ScopeTypeEnum::PAIR,
                    scopeId: (int) $expired->pair_id,
                    actorId: 0,
                    type: 'borrow_request.cash_receipt_timed_out',
                    entityType: 'borrow_request',
                    entityId: (int) $expired->id,
                    payload: [
                        'status' => (int) $expired->status->value,
                        'timeout_hours' => $timeoutHours,
                    ],
                );
            });

        return [
            'expired_count' => count($expiredBorrowRequestIds),
            'borrow_request_ids' => $expiredBorrowRequestIds,
        ];
    }
}
