<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Pairs\ObligationConsolidations;

use App\Domain\ObligationConsolidations\Actions\DecidePairObligationConsolidationProposalAction;
use App\Domain\ObligationConsolidations\Models\ObligationConsolidationProposal;
use App\Domain\Pairs\Models\Pair;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

final class DecidePairObligationConsolidationController extends Controller
{
    public function __construct(
        private readonly DecidePairObligationConsolidationProposalAction $action,
    ) {
    }

    public function __invoke(Request $request, Pair $pair, ObligationConsolidationProposal $proposal): JsonResponse
    {
        $validated = $request->validate([
            'decision' => ['required', 'string', Rule::in(['accept', 'reject'])],
            'accepted_consolidation_terms' => ['exclude_unless:decision,accept', 'required', 'accepted'],
            'accepted_consolidation_document_hash' => ['exclude_unless:decision,accept', 'required', 'string', 'size:64'],
            'rejection_reason' => ['exclude_unless:decision,reject', 'nullable', 'string', 'max:1000'],
        ]);

        return response()->json([
            'data' => $this->action->execute(
                pair: $pair,
                proposal: $proposal,
                actorId: (int) $request->user()->getKey(),
                decision: (string) $validated['decision'],
                acceptedDocumentHash: $validated['accepted_consolidation_document_hash'] ?? null,
                rejectionReason: $validated['rejection_reason'] ?? null,
            ),
        ]);
    }
}
