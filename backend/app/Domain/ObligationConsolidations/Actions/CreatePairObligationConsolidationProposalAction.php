<?php

declare(strict_types=1);

namespace App\Domain\ObligationConsolidations\Actions;

use App\Domain\ObligationConsolidations\Enums\ObligationConsolidationStatusEnum;
use App\Domain\ObligationConsolidations\Models\ObligationConsolidationItem;
use App\Domain\ObligationConsolidations\Models\ObligationConsolidationProposal;
use App\Domain\Obligations\Models\Obligation;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Shared\Enums\CurrencyCodeEnum;
use App\Domain\Shared\Exceptions\DomainException;
use Illuminate\Support\Facades\DB;
use Throwable;

final readonly class CreatePairObligationConsolidationProposalAction
{
    public function __construct(
        private BuildPairObligationConsolidationPreviewAction $previewBuilder,
        private FormatObligationConsolidationProposalAction $formatter,
    ) {
    }

    /**
     * @param array<int,int>|null $obligationIds
     * @return array<string,mixed>
     * @throws Throwable
     */
    public function execute(
        Pair $pair,
        int $actorId,
        CurrencyCodeEnum $targetCurrency,
        ?array $obligationIds = null,
        ?string $title = null,
        ?string $dueDate = null,
    ): array {
        $initialPreview = $this->previewBuilder->execute(
            pair: $pair,
            actorId: $actorId,
            targetCurrency: $targetCurrency,
            obligationIds: $obligationIds,
            title: $title,
            dueDate: $dueDate,
        );

        $selectedObligationIds = array_map(
            static fn (array $item): int => (int) $item['obligation_id'],
            (array) $initialPreview['items']
        );
        sort($selectedObligationIds);

        return DB::transaction(function () use (
            $pair,
            $actorId,
            $targetCurrency,
            $selectedObligationIds,
            $title,
            $dueDate,
        ): array {
            Obligation::query()
                ->whereIn('id', $selectedObligationIds)
                ->orderBy('id')
                ->lockForUpdate()
                ->get(['id']);

            $this->expireStaleReservationsForObligations($selectedObligationIds);
            $this->assertNoPendingProposalForObligations($selectedObligationIds);

            // Rebuild under the source-obligation locks so amount and eligibility cannot change mid-creation.
            $preview = $this->previewBuilder->execute(
                pair: $pair,
                actorId: $actorId,
                targetCurrency: $targetCurrency,
                obligationIds: $selectedObligationIds,
                title: $title,
                dueDate: $dueDate,
            );

            /** @var ObligationConsolidationProposal $proposal */
            $proposal = ObligationConsolidationProposal::query()->create([
                'pair_id' => (int) $preview['pair_id'],
                'requester_id' => (int) $preview['requester_id'],
                'reviewer_id' => (int) $preview['reviewer_id'],
                'debtor_id' => (int) $preview['debtor_id'],
                'creditor_id' => (int) $preview['creditor_id'],
                'status' => ObligationConsolidationStatusEnum::PENDING,
                'title' => (string) $preview['title'],
                'period' => $preview['period'] ?? null,
                'due_date' => $preview['due_date'] ?? null,
                'target_currency_code' => (string) $preview['target_currency_code'],
                'target_amount' => (int) $preview['target_amount_minor'],
                'source_totals' => (array) $preview['source_totals'],
                'document_payload' => (array) $preview['acceptance_document'],
                'document_hash' => (string) $preview['acceptance_document']['content_hash'],
                'acceptance_text' => (string) $preview['acceptance_text'],
                'expires_at' => now()->addHours(max(
                    1,
                    (int) config('obligations.consolidation.pending_timeout_hours', 72)
                )),
            ]);

            foreach ((array) $preview['items'] as $item) {
                ObligationConsolidationItem::query()->create([
                    'proposal_id' => (int) $proposal->id,
                    'obligation_id' => (int) $item['obligation_id'],
                    'active_obligation_id' => (int) $item['obligation_id'],
                    'source_type' => (int) $item['source_type'],
                    'source_id' => (int) $item['source_id'],
                    'source_title' => $item['title'] ?? null,
                    'source_period' => $item['period'] ?? null,
                    'source_due_date' => $item['due_date'] ?? null,
                    'original_currency_code' => (string) $item['original_currency_code'],
                    'original_amount' => (int) $item['original_amount_minor'],
                    'remaining_amount' => (int) $item['remaining_amount_minor'],
                    'converted_amount' => (int) $item['converted_amount_minor'],
                    'fx_rate' => (string) $item['fx_rate'],
                    'item_payload' => $item,
                ]);
            }

            return $this->formatter->execute($proposal->refresh());
        });
    }

    /**
     * @param array<int,int> $obligationIds
     */
    private function assertNoPendingProposalForObligations(array $obligationIds): void
    {
        $obligationIds = array_values(array_unique(array_filter($obligationIds)));
        if ($obligationIds === []) {
            return;
        }

        $hasPending = DB::table('obligation_consolidation_items as i')
            ->join('obligation_consolidation_proposals as p', 'p.id', '=', 'i.proposal_id')
            ->whereIn('i.obligation_id', $obligationIds)
            ->where('p.status', ObligationConsolidationStatusEnum::PENDING->value)
            ->exists();

        if (! $hasPending) {
            return;
        }

        throw new DomainException(
            message: 'One or more obligations already have a pending consolidation proposal.',
            status: 409,
            codeKey: 'obligation_consolidation.pending_exists'
        );
    }

    /**
     * Release reservations that have already reached their immutable expiry time.
     *
     * @param array<int,int> $obligationIds
     */
    private function expireStaleReservationsForObligations(array $obligationIds): void
    {
        $proposalIds = DB::table('obligation_consolidation_items as items')
            ->join('obligation_consolidation_proposals as proposals', 'proposals.id', '=', 'items.proposal_id')
            ->whereIn('items.obligation_id', $obligationIds)
            ->where('proposals.status', ObligationConsolidationStatusEnum::PENDING->value)
            ->whereNotNull('proposals.expires_at')
            ->where('proposals.expires_at', '<=', now())
            ->orderBy('proposals.id')
            ->pluck('proposals.id')
            ->unique()
            ->values()
            ->all();

        if ($proposalIds === []) {
            return;
        }

        $proposals = ObligationConsolidationProposal::query()
            ->whereIn('id', $proposalIds)
            ->orderBy('id')
            ->lockForUpdate()
            ->get();

        foreach ($proposals as $proposal) {
            if ($proposal->status !== ObligationConsolidationStatusEnum::PENDING
                || $proposal->expires_at === null
                || $proposal->expires_at->isFuture()) {
                continue;
            }

            ObligationConsolidationItem::query()
                ->where('proposal_id', $proposal->id)
                ->update(['active_obligation_id' => null]);
            $proposal->status = ObligationConsolidationStatusEnum::EXPIRED;
            $proposal->save();
        }
    }
}
