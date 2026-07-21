<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Pairs\ObligationConsolidations;

use App\Domain\ObligationConsolidations\Actions\EnsureObligationConsolidationEnabledAction;
use App\Domain\ObligationConsolidations\Actions\FormatObligationConsolidationProposalAction;
use App\Domain\ObligationConsolidations\Models\ObligationConsolidationProposal;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Shared\Exceptions\DomainException;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

final class ShowPairObligationConsolidationController extends Controller
{
    public function __construct(
        private readonly EnsureObligationConsolidationEnabledAction $featureGate,
        private readonly FormatObligationConsolidationProposalAction $formatter,
    ) {
    }

    public function __invoke(Request $request, Pair $pair, ObligationConsolidationProposal $proposal): JsonResponse
    {
        $this->featureGate->execute();
        $actorId = (int) $request->user()->getKey();

        if (! $pair->hasUser($actorId)
            || (int) $proposal->pair_id !== (int) $pair->id
            || ! in_array($actorId, [(int) $proposal->requester_id, (int) $proposal->reviewer_id], true)) {
            throw new DomainException(
                message: 'Consolidation proposal not found in this pair.',
                status: 404,
                codeKey: 'obligation_consolidation.not_found'
            );
        }

        return response()->json([
            'data' => $this->formatter->execute($proposal),
        ]);
    }
}
