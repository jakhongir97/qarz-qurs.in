<?php

declare(strict_types=1);

namespace App\Domain\ObligationConsolidations\Actions;

use App\Domain\ObligationConsolidations\Models\ObligationConsolidationItem;
use App\Domain\ObligationConsolidations\Models\ObligationConsolidationProposal;
use App\Domain\Shared\Support\Money;

final readonly class FormatObligationConsolidationProposalAction
{
    /**
     * @return array<string,mixed>
     */
    public function execute(ObligationConsolidationProposal $proposal): array
    {
        $proposal->loadMissing(['items']);

        return [
            'id' => (int) $proposal->id,
            'pair_id' => (int) $proposal->pair_id,
            'requester_id' => (int) $proposal->requester_id,
            'reviewer_id' => (int) $proposal->reviewer_id,
            'debtor_id' => (int) $proposal->debtor_id,
            'creditor_id' => (int) $proposal->creditor_id,
            'status' => (int) $proposal->status->value,
            'status_label' => $proposal->status->label(),
            'title' => (string) $proposal->title,
            'period' => $proposal->period,
            'due_date' => $proposal->due_date?->toDateString(),
            'target_currency_code' => $proposal->target_currency_code->value,
            'target_amount' => Money::fromMinor((int) $proposal->target_amount),
            'target_amount_minor' => (int) $proposal->target_amount,
            'source_totals' => $proposal->source_totals,
            'acceptance_text' => (string) $proposal->acceptance_text,
            'document_hash' => (string) $proposal->document_hash,
            'acceptance_document' => $proposal->document_payload,
            'accepted_by_user_id' => $proposal->accepted_by_user_id,
            'rejected_by_user_id' => $proposal->rejected_by_user_id,
            'applied_obligation_id' => $proposal->applied_obligation_id,
            'rejection_reason' => $proposal->rejection_reason,
            'accepted_at' => $proposal->accepted_at?->toIso8601String(),
            'rejected_at' => $proposal->rejected_at?->toIso8601String(),
            'expires_at' => $proposal->expires_at?->toIso8601String(),
            'created_at' => $proposal->created_at?->toIso8601String(),
            'updated_at' => $proposal->updated_at?->toIso8601String(),
            'items' => $proposal->items
                ->map(static fn (ObligationConsolidationItem $item): array => [
                    'id' => (int) $item->id,
                    'obligation_id' => (int) $item->obligation_id,
                    'source_type' => (int) $item->source_type->value,
                    'source_type_label' => $item->source_type->label(),
                    'source_id' => (int) $item->source_id,
                    'title' => $item->source_title,
                    'period' => $item->source_period,
                    'due_date' => $item->source_due_date?->toDateString(),
                    'original_currency_code' => $item->original_currency_code->value,
                    'original_amount' => Money::fromMinor((int) $item->original_amount),
                    'remaining_amount' => Money::fromMinor((int) $item->remaining_amount),
                    'remaining_amount_minor' => (int) $item->remaining_amount,
                    'converted_amount' => Money::fromMinor((int) $item->converted_amount),
                    'converted_amount_minor' => (int) $item->converted_amount,
                    'target_currency_code' => $proposal->target_currency_code->value,
                    'fx_rate' => (string) $item->fx_rate,
                ])
                ->values(),
        ];
    }
}
