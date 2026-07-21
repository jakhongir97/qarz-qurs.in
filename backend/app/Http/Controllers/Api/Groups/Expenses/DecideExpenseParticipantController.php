<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Groups\Expenses;

use App\Domain\Expenses\Actions\Groups\DecideExpenseParticipantAction;
use App\Domain\Expenses\Enums\ExpenseParticipantStatusEnum;
use App\Domain\Expenses\Models\Expense;
use App\Domain\Groups\Models\Group;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;
use Symfony\Component\HttpFoundation\Response;
use Throwable;

final class DecideExpenseParticipantController extends Controller
{
    /**
     * @throws Throwable
     */
    public function __invoke(
        Request $request,
        Group $group,
        Expense $expense,
        DecideExpenseParticipantAction $action,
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
            expense: $expense,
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

    private function mapDecision(string $decision): ExpenseParticipantStatusEnum
    {
        return $decision === 'accept'
            ? ExpenseParticipantStatusEnum::ACCEPTED
            : ExpenseParticipantStatusEnum::REJECTED;
    }
}
