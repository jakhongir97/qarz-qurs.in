<?php

declare(strict_types=1);

namespace App\Domain\ObligationConsolidations\Actions;

use App\Domain\ObligationConsolidations\Models\ObligationConsolidationProposal;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Shared\Exceptions\DomainException;

final readonly class ListPairObligationConsolidationProposalsAction
{
    public function __construct(
        private EnsureObligationConsolidationEnabledAction $featureGate,
        private ExpireStaleObligationConsolidationProposalsAction $expireStale,
        private FormatObligationConsolidationProposalAction $formatter,
    ) {
    }

    /**
     * @return array<int,array<string,mixed>>
     */
    public function execute(Pair $pair, int $actorId): array
    {
        $this->featureGate->execute();

        if (! $pair->hasUser($actorId)) {
            throw new DomainException(
                message: 'You are not a member of this pair.',
                status: 403,
                codeKey: 'pair.not_member'
            );
        }

        $this->expireStale->execute();

        return ObligationConsolidationProposal::query()
            ->with('items')
            ->where('pair_id', (int) $pair->id)
            ->where(static function ($query) use ($actorId): void {
                $query->where('requester_id', $actorId)
                    ->orWhere('reviewer_id', $actorId);
            })
            ->latest('id')
            ->limit(100)
            ->get()
            ->map(fn (ObligationConsolidationProposal $proposal): array => $this->formatter->execute($proposal))
            ->values()
            ->all();
    }
}
