<?php

declare(strict_types=1);

namespace App\Domain\BorrowRequests\Actions;

use App\Domain\BorrowRequests\Models\BorrowRequest;
use App\Domain\BorrowRequests\Models\BorrowRequestDisbursement;
use App\Domain\Obligations\Enums\ObligationSourceTypeEnum;
use App\Domain\Obligations\Models\Obligation;
use App\Domain\Shared\Support\Money;

final readonly class BuildBorrowRequestDataAction
{
    /**
     * @return array<string, mixed>
     */
    public function execute(BorrowRequest $borrowRequest, bool $includeDetails = true): array
    {
        $borrowRequest->loadMissing([
            'borrower:id,first_name,last_name',
            'lender:id,first_name,last_name',
        ]);

        $data = [
            'id' => (int) $borrowRequest->id,
            'pair_id' => (int) $borrowRequest->pair_id,
            'creator_id' => (int) $borrowRequest->creator_id,
            'borrower_id' => (int) $borrowRequest->borrower_id,
            'lender_id' => (int) $borrowRequest->lender_id,
            'title' => (string) $borrowRequest->title,
            'note' => $borrowRequest->note,
            'amount' => (string) $borrowRequest->amount,
            'currency_code' => (string) $borrowRequest->currency_code->value,
            'status' => (int) $borrowRequest->status->value,
            'accepted_at' => $borrowRequest->accepted_at?->toIso8601String(),
            'rejected_at' => $borrowRequest->rejected_at?->toIso8601String(),
            'funded_at' => $borrowRequest->funded_at?->toIso8601String(),
            'settled_at' => $borrowRequest->settled_at?->toIso8601String(),
            'created_at' => $borrowRequest->created_at?->toIso8601String(),
            'updated_at' => $borrowRequest->updated_at?->toIso8601String(),
            'borrower' => [
                'id' => (int) $borrowRequest->borrower_id,
                'full_name' => trim((string) ($borrowRequest->borrower?->full_name ?? '')),
            ],
            'lender' => [
                'id' => (int) $borrowRequest->lender_id,
                'full_name' => trim((string) ($borrowRequest->lender?->full_name ?? '')),
            ],
        ];

        if (! $includeDetails) {
            return $data;
        }

        /** @var BorrowRequestDisbursement|null $disbursement */
        $disbursement = $borrowRequest->disbursements()
            ->latest('id')
            ->first();

        /** @var Obligation|null $obligation */
        $obligation = Obligation::query()
            ->with('allocations')
            ->where('source_type', ObligationSourceTypeEnum::BORROW_REQUEST)
            ->where('source_id', (int) $borrowRequest->id)
            ->latest('id')
            ->first();

        $data['latest_disbursement'] = $disbursement === null
            ? null
            : [
                'id' => (int) $disbursement->id,
                'method' => (int) $disbursement->method->value,
                'status' => (int) $disbursement->status->value,
                'provider' => $disbursement->provider,
                'provider_reference' => $disbursement->provider_reference,
                'failure_reason' => $disbursement->failure_reason,
                'started_at' => $disbursement->started_at?->toIso8601String(),
                'handed_over_at' => $disbursement->handed_over_at?->toIso8601String(),
                'completed_at' => $disbursement->completed_at?->toIso8601String(),
                'failed_at' => $disbursement->failed_at?->toIso8601String(),
            ];

        if ($obligation === null) {
            $data['obligation'] = null;

            return $data;
        }

        $paidMinor = (int) $obligation->allocations->sum('amount');
        $remainingMinor = max(((int) $obligation->amount) - $paidMinor, 0);

        $data['obligation'] = [
            'id' => (int) $obligation->id,
            'creditor_id' => (int) $obligation->creditor_id,
            'debtor_id' => (int) $obligation->debtor_id,
            'amount' => Money::fromMinor((int) $obligation->amount),
            'amount_paid' => Money::fromMinor($paidMinor),
            'remaining_amount' => Money::fromMinor($remainingMinor),
            'status' => (int) $obligation->statusEnum()->value,
            'settled_at' => $obligation->settled_at?->toIso8601String(),
        ];

        return $data;
    }
}
