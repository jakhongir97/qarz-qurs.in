<?php

declare(strict_types=1);

namespace App\Domain\ObligationConsolidations\Actions;

use App\Domain\ObligationConsolidations\Enums\ObligationConsolidationStatusEnum;
use App\Domain\ObligationConsolidations\Models\ObligationConsolidationItem;
use App\Domain\ObligationConsolidations\Models\ObligationConsolidationProposal;
use App\Domain\Obligations\Enums\ObligationSourceTypeEnum;
use App\Domain\Obligations\Enums\ObligationStatusEnum;
use App\Domain\Obligations\Models\Obligation;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Payments\Support\ActiveCashPaymentRequestQuery;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;
use App\Domain\Users\Actions\SyncUserBalanceTotalsAction;
use Illuminate\Support\Facades\DB;
use Throwable;

final readonly class DecidePairObligationConsolidationProposalAction
{
    public function __construct(
        private EnsureObligationConsolidationEnabledAction $featureGate,
        private FormatObligationConsolidationProposalAction $formatter,
        private SyncUserBalanceTotalsAction $syncUserBalanceTotals,
    ) {
    }

    /**
     * @return array<string,mixed>
     * @throws Throwable
     */
    public function execute(
        Pair $pair,
        ObligationConsolidationProposal $proposal,
        int $actorId,
        string $decision,
        ?string $acceptedDocumentHash = null,
        ?string $rejectionReason = null,
    ): array {
        $this->featureGate->execute();

        if (! $pair->hasUser($actorId)) {
            throw new DomainException(
                message: 'You are not a member of this pair.',
                status: 403,
                codeKey: 'pair.not_member'
            );
        }

        $sourceObligationIds = $proposal->items()
            ->orderBy('obligation_id')
            ->pluck('obligation_id')
            ->map(static fn (mixed $id): int => (int) $id)
            ->all();

        $result = DB::transaction(function () use (
            $pair,
            $proposal,
            $actorId,
            $decision,
            $acceptedDocumentHash,
            $rejectionReason,
            $sourceObligationIds,
        ): array {
            Obligation::query()
                ->whereIn('id', $sourceObligationIds)
                ->orderBy('id')
                ->lockForUpdate()
                ->get(['id']);

            /** @var ObligationConsolidationProposal $locked */
            $locked = ObligationConsolidationProposal::query()
                ->whereKey((int) $proposal->id)
                ->lockForUpdate()
                ->firstOrFail();

            if ((int) $locked->pair_id !== (int) $pair->id) {
                throw new DomainException(
                    message: 'Consolidation proposal does not belong to this pair.',
                    status: 404,
                    codeKey: 'obligation_consolidation.not_in_pair'
                );
            }

            if ((int) $locked->reviewer_id !== $actorId) {
                throw new DomainException(
                    message: 'Only the proposal reviewer can decide this consolidation.',
                    status: 403,
                    codeKey: 'obligation_consolidation.only_reviewer_can_decide'
                );
            }

            if ($locked->status === ObligationConsolidationStatusEnum::PENDING
                && $locked->expires_at !== null
                && $locked->expires_at->isPast()) {
                ObligationConsolidationItem::query()
                    ->where('proposal_id', $locked->id)
                    ->update(['active_obligation_id' => null]);
                $locked->status = ObligationConsolidationStatusEnum::EXPIRED;
                $locked->save();

                return ['__expired' => true];
            }

            if ($locked->status !== ObligationConsolidationStatusEnum::PENDING) {
                throw new DomainException(
                    message: 'Consolidation proposal has already been decided.',
                    status: 409,
                    codeKey: 'obligation_consolidation.not_pending'
                );
            }

            if ($decision === 'reject') {
                ObligationConsolidationItem::query()
                    ->where('proposal_id', $locked->id)
                    ->update(['active_obligation_id' => null]);
                $locked->status = ObligationConsolidationStatusEnum::REJECTED;
                $locked->rejected_by_user_id = $actorId;
                $locked->rejected_at = now();
                $locked->rejection_reason = $rejectionReason;
                $locked->save();

                return $this->formatter->execute($locked->refresh());
            }

            if ($decision !== 'accept') {
                throw new DomainException(
                    message: 'Invalid consolidation decision.',
                    status: 422,
                    codeKey: 'obligation_consolidation.decision_invalid'
                );
            }

            if ($acceptedDocumentHash === null || $acceptedDocumentHash === '') {
                throw new DomainException(
                    message: 'Accepted consolidation document hash is required.',
                    status: 422,
                    codeKey: 'obligation_consolidation.document_hash_required'
                );
            }

            if (! hash_equals((string) $locked->document_hash, $acceptedDocumentHash)) {
                throw new DomainException(
                    message: 'Accepted consolidation document does not match the current proposal.',
                    status: 409,
                    codeKey: 'obligation_consolidation.document_hash_mismatch'
                );
            }

            $items = $locked->items()->get();
            if ($items->isEmpty()) {
                throw new DomainException(
                    message: 'Consolidation proposal has no items.',
                    status: 409,
                    codeKey: 'obligation_consolidation.items_missing'
                );
            }

            $obligations = Obligation::query()
                ->whereIn('id', $items->pluck('obligation_id')->all())
                ->lockForUpdate()
                ->get()
                ->keyBy('id');

            foreach ($items as $item) {
                $obligation = $obligations->get((int) $item->obligation_id);
                if (! $obligation instanceof Obligation) {
                    throw new DomainException(
                        message: 'A source obligation no longer exists.',
                        status: 409,
                        codeKey: 'obligation_consolidation.source_missing'
                    );
                }

                $this->assertSourceObligationStillMatches($locked, $item, $obligation);
            }

            $this->assertNoPendingCashPaymentRequests($items->pluck('obligation_id')->map(
                static fn ($id): int => (int) $id
            )->all());

            foreach ($items as $item) {
                /** @var Obligation $obligation */
                $obligation = $obligations->get((int) $item->obligation_id);
                $obligation->status = ObligationStatusEnum::CLOSED;
                $obligation->settled_at = null;
                $obligation->save();
            }

            /** @var Obligation $newObligation */
            $newObligation = Obligation::query()->create([
                'scope_type' => ScopeTypeEnum::PAIR,
                'scope_id' => (int) $locked->pair_id,
                'source_type' => ObligationSourceTypeEnum::CONSOLIDATION,
                'source_id' => (int) $locked->id,
                'creditor_id' => (int) $locked->creditor_id,
                'debtor_id' => (int) $locked->debtor_id,
                'amount' => (int) $locked->target_amount,
                'currency_code' => $locked->target_currency_code,
                'status' => ObligationStatusEnum::OPEN,
                'settled_at' => null,
            ]);

            $locked->status = ObligationConsolidationStatusEnum::ACCEPTED;
            $locked->accepted_by_user_id = $actorId;
            $locked->accepted_at = now();
            $locked->applied_obligation_id = (int) $newObligation->id;
            $locked->save();
            ObligationConsolidationItem::query()
                ->where('proposal_id', $locked->id)
                ->update(['active_obligation_id' => null]);

            $this->syncUserBalanceTotals->execute([
                (int) $locked->debtor_id,
                (int) $locked->creditor_id,
            ]);

            return $this->formatter->execute($locked->refresh());
        });

        if (($result['__expired'] ?? false) === true) {
            throw new DomainException(
                message: 'Consolidation proposal has expired.',
                status: 409,
                codeKey: 'obligation_consolidation.expired'
            );
        }

        return $result;
    }

    /**
     * @param array<int,int> $obligationIds
     */
    private function assertNoPendingCashPaymentRequests(array $obligationIds): void
    {
        $at = now();
        $hasPendingCashRequest = DB::table('cash_payment_request_allocations as cpa')
            ->join('cash_payment_requests as cpr', 'cpr.id', '=', 'cpa.cash_payment_request_id')
            ->whereIn('cpa.obligation_id', $obligationIds);
        $hasPendingCashRequest = ActiveCashPaymentRequestQuery::apply($hasPendingCashRequest, $at)
            ->exists();

        if (! $hasPendingCashRequest) {
            return;
        }

        throw new DomainException(
            message: 'A source obligation has a pending cash payment confirmation.',
            status: 409,
            codeKey: 'obligation_consolidation.pending_cash_payment_exists'
        );
    }

    private function assertSourceObligationStillMatches(
        ObligationConsolidationProposal $proposal,
        ObligationConsolidationItem $item,
        Obligation $obligation,
    ): void {
        $scopeType = $obligation->scope_type instanceof \BackedEnum
            ? $obligation->scope_type->value
            : (int) $obligation->scope_type;

        if ($scopeType !== ScopeTypeEnum::PAIR->value
            || (int) $obligation->scope_id !== (int) $proposal->pair_id
            || (int) $obligation->debtor_id !== (int) $proposal->debtor_id
            || (int) $obligation->creditor_id !== (int) $proposal->creditor_id
            || $obligation->status !== ObligationStatusEnum::OPEN) {
            throw new DomainException(
                message: 'A source obligation is no longer eligible for consolidation.',
                status: 409,
                codeKey: 'obligation_consolidation.source_not_eligible'
            );
        }

        if ((int) $obligation->remainingAmount() !== (int) $item->remaining_amount) {
            throw new DomainException(
                message: 'A source obligation changed after the proposal was created.',
                status: 409,
                codeKey: 'obligation_consolidation.source_changed'
            );
        }
    }
}
