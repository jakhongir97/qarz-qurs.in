<?php

declare(strict_types=1);

namespace App\Domain\ObligationConsolidations\Actions;

use App\Domain\ObligationConsolidations\Enums\ObligationConsolidationStatusEnum;
use App\Domain\ObligationConsolidations\Models\ObligationConsolidationItem;
use App\Domain\ObligationConsolidations\Models\ObligationConsolidationProposal;
use App\Domain\Obligations\Models\Obligation;
use Illuminate\Support\Facades\DB;

final class ExpireStaleObligationConsolidationProposalsAction
{
    /** @return array{expired_count:int} */
    public function execute(): array
    {
        $expiredCount = 0;

        ObligationConsolidationProposal::query()
            ->where('status', ObligationConsolidationStatusEnum::PENDING)
            ->whereNotNull('expires_at')
            ->where('expires_at', '<=', now())
            ->orderBy('id')
            ->pluck('id')
            ->each(function (int $proposalId) use (&$expiredCount): void {
                $expired = DB::transaction(static function () use ($proposalId): bool {
                    $obligationIds = ObligationConsolidationItem::query()
                        ->where('proposal_id', $proposalId)
                        ->orderBy('obligation_id')
                        ->pluck('obligation_id')
                        ->map(static fn (mixed $id): int => (int) $id)
                        ->all();

                    Obligation::query()
                        ->whereIn('id', $obligationIds)
                        ->orderBy('id')
                        ->lockForUpdate()
                        ->get(['id']);

                    $proposal = ObligationConsolidationProposal::query()
                        ->whereKey($proposalId)
                        ->lockForUpdate()
                        ->first();

                    if (! $proposal instanceof ObligationConsolidationProposal
                        || $proposal->status !== ObligationConsolidationStatusEnum::PENDING
                        || $proposal->expires_at === null
                        || $proposal->expires_at->isFuture()) {
                        return false;
                    }

                    ObligationConsolidationItem::query()
                        ->where('proposal_id', $proposalId)
                        ->update(['active_obligation_id' => null]);
                    $proposal->status = ObligationConsolidationStatusEnum::EXPIRED;
                    $proposal->save();

                    return true;
                });

                if ($expired) {
                    $expiredCount++;
                }
            });

        return ['expired_count' => $expiredCount];
    }
}
