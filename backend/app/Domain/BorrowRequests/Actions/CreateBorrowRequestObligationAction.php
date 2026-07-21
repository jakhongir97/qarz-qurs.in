<?php

declare(strict_types=1);

namespace App\Domain\BorrowRequests\Actions;

use App\Domain\BorrowRequests\Models\BorrowRequest;
use App\Domain\Obligations\Actions\ApplyScopeAutoNettingAction;
use App\Domain\Obligations\Enums\ObligationSourceTypeEnum;
use App\Domain\Obligations\Enums\ObligationStatusEnum;
use App\Domain\Obligations\Models\Obligation;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Support\Money;
use App\Domain\Users\Actions\SyncUserBalanceTotalsAction;

final readonly class CreateBorrowRequestObligationAction
{
    public function __construct(
        private SyncUserBalanceTotalsAction $syncUserBalanceTotals,
        private ApplyScopeAutoNettingAction $applyScopeAutoNetting,
    ) {
    }

    public function execute(BorrowRequest $borrowRequest): Obligation
    {
        /** @var Obligation $obligation */
        $obligation = Obligation::query()->updateOrCreate(
            [
                'scope_type' => ScopeTypeEnum::PAIR,
                'scope_id' => (int) $borrowRequest->pair_id,
                'source_type' => ObligationSourceTypeEnum::BORROW_REQUEST,
                'source_id' => (int) $borrowRequest->id,
                'creditor_id' => (int) $borrowRequest->lender_id,
                'debtor_id' => (int) $borrowRequest->borrower_id,
            ],
            [
                'amount' => Money::toMinor((string) $borrowRequest->amount),
                'currency_code' => $borrowRequest->currency_code,
                'status' => ObligationStatusEnum::OPEN,
                'settled_at' => null,
            ]
        );

        $this->syncUserBalanceTotals->execute([
            (int) $borrowRequest->borrower_id,
            (int) $borrowRequest->lender_id,
        ]);

        $this->applyScopeAutoNetting->execute(
            scopeType: ScopeTypeEnum::PAIR,
            scopeId: (int) $borrowRequest->pair_id,
        );

        return $obligation->refresh();
    }
}
