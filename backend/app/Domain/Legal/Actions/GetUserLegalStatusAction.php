<?php

declare(strict_types=1);

namespace App\Domain\Legal\Actions;

use App\Domain\Legal\Models\LegalAcceptance;
use App\Domain\Legal\Models\LegalDocumentVersion;
use App\Domain\Users\Models\User;

final readonly class GetUserLegalStatusAction
{
    public function __construct(
        private ListRequiredLegalDocumentsAction $listRequiredLegalDocuments,
    ) {}

    /**
     * @return array<string,mixed>
     */
    public function execute(?User $user, string $context = 'app'): array
    {
        $requiredVersions = $this->listRequiredLegalDocuments->execute($context);
        $requiredVersionIds = $requiredVersions->pluck('id')->map(static fn (mixed $id): int => (int) $id)->all();
        $acceptedByVersionId = [];

        if ($user !== null && $requiredVersionIds !== []) {
            $acceptedByVersionId = LegalAcceptance::query()
                ->where('user_id', $user->id)
                ->whereIn('legal_document_version_id', $requiredVersionIds)
                ->get()
                ->keyBy('legal_document_version_id')
                ->all();
        }

        $missingVersions = $requiredVersions
            ->filter(static fn (LegalDocumentVersion $version): bool => ! array_key_exists($version->id, $acceptedByVersionId))
            ->values();

        return [
            'acceptance_required' => $missingVersions->isNotEmpty(),
            'required_documents' => $missingVersions
                ->map(static fn (LegalDocumentVersion $version): array => $version->publicPayload())
                ->values()
                ->all(),
            'current_required_documents' => $requiredVersions
                ->map(static fn (LegalDocumentVersion $version): array => $version->publicPayload())
                ->values()
                ->all(),
        ];
    }
}
