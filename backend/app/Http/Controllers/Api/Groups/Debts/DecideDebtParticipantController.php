<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Groups\Debts;

use App\Domain\Debts\Actions\Groups\DecideDebtParticipantAction;
use App\Domain\Debts\Enums\DebtParticipantStatusEnum;
use App\Domain\Debts\Models\Debt;
use App\Domain\Groups\Models\Group;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;
use Symfony\Component\HttpFoundation\Response;
use Throwable;

final class DecideDebtParticipantController extends Controller
{
    /**
     * @throws Throwable
     */
    public function __invoke(
        Request $request,
        Group $group,
        Debt $debt,
        DecideDebtParticipantAction $action,
    ): JsonResponse {
        $this->authorize('view', $group);

        $validated = $request->validate([
            'decision' => ['required', 'string', Rule::in(['accept', 'reject'])],
            'accepted_obligation_terms' => ['exclude_unless:decision,accept', 'required', 'accepted'],
            'accepted_obligation_document_hash' => ['exclude_unless:decision,accept', 'required', 'string', 'size:64'],
            'device_id' => ['nullable', 'string', 'max:255'],
            'app_version' => ['nullable', 'string', 'max:50'],
            'locale' => ['nullable', 'string', 'max:12'],
        ]);

        $result = $action->execute(
            group: $group,
            debt: $debt,
            actorId: (int) $request->user()->getKey(),
            decision: $this->mapDecision((string) $validated['decision']),
            acceptedDocumentHash: $validated['accepted_obligation_document_hash'] ?? null,
            acceptanceMetadata: [
                'ip_address' => $request->ip(),
                'user_agent' => $request->userAgent(),
                'device_id' => $validated['device_id'] ?? null,
                'app_version' => $validated['app_version'] ?? null,
                'locale' => $validated['locale'] ?? null,
            ],
        );

        return response()->json($result, Response::HTTP_OK);
    }

    private function mapDecision(string $decision): DebtParticipantStatusEnum
    {
        return $decision === 'accept'
            ? DebtParticipantStatusEnum::ACCEPTED
            : DebtParticipantStatusEnum::REJECTED;
    }
}
