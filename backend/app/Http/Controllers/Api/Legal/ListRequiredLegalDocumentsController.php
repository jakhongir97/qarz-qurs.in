<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Legal;

use App\Domain\Legal\Actions\GetUserLegalStatusAction;
use App\Domain\Legal\Actions\ListRequiredLegalDocumentsAction;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

final class ListRequiredLegalDocumentsController extends Controller
{
    public function __construct(
        private readonly ListRequiredLegalDocumentsAction $listRequiredLegalDocuments,
        private readonly GetUserLegalStatusAction $getUserLegalStatus,
    ) {}

    public function __invoke(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'context' => ['nullable', 'string', Rule::in(['auth', 'app'])],
        ]);

        $context = (string) ($validated['context'] ?? 'auth');
        $user = $request->user();

        if ($user) {
            return response()->json([
                'data' => [
                    'context' => $context,
                    ...$this->getUserLegalStatus->execute($user, $context),
                ],
            ]);
        }

        $versions = $this->listRequiredLegalDocuments->execute($context);

        return response()->json([
            'data' => [
                'context' => $context,
                'acceptance_required' => $versions->isNotEmpty(),
                'required_documents' => $versions
                    ->map(static fn ($version): array => $version->publicPayload())
                    ->values()
                    ->all(),
            ],
        ]);
    }
}
