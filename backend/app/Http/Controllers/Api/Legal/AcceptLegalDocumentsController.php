<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Legal;

use App\Domain\Legal\Actions\EnsureRequiredLegalDocumentsAcceptedAction;
use App\Domain\Legal\Actions\GetUserLegalStatusAction;
use App\Domain\Legal\Actions\RecordLegalAcceptancesAction;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

final class AcceptLegalDocumentsController extends Controller
{
    public function __construct(
        private readonly EnsureRequiredLegalDocumentsAcceptedAction $ensureRequiredLegalDocumentsAccepted,
        private readonly RecordLegalAcceptancesAction $recordLegalAcceptances,
        private readonly GetUserLegalStatusAction $getUserLegalStatus,
    ) {}

    public function __invoke(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'context' => ['nullable', 'string', Rule::in(['app'])],
            'accepted_legal_documents' => ['required', 'array', 'min:1'],
            'accepted_legal_documents.*.code' => ['required', 'string', 'max:64'],
            'accepted_legal_documents.*.version' => ['required', 'string', 'max:64'],
            'accepted_legal_documents.*.content_hash' => ['nullable', 'string', 'size:64'],
            'device_id' => ['nullable', 'string', 'max:191'],
            'app_version' => ['nullable', 'string', 'max:64'],
            'locale' => ['nullable', 'string', 'max:16'],
        ]);

        $context = (string) ($validated['context'] ?? 'app');
        $user = $request->user();
        $versions = $this->ensureRequiredLegalDocumentsAccepted->execute(
            $context,
            (array) $validated['accepted_legal_documents'],
        );

        $acceptances = $this->recordLegalAcceptances->execute(
            versions: $versions,
            context: $context,
            user: $user,
            metadata: [
                'ip_address' => $request->ip(),
                'user_agent' => $request->userAgent(),
                'device_id' => $validated['device_id'] ?? null,
                'app_version' => $validated['app_version'] ?? null,
                'locale' => $validated['locale'] ?? null,
            ],
        );

        return response()->json([
            'data' => [
                'accepted_documents' => $acceptances
                    ->map(static fn ($acceptance): array => $acceptance->publicPayload())
                    ->values()
                    ->all(),
                'legal' => $this->getUserLegalStatus->execute($user, $context),
            ],
        ], 201);
    }
}
