<?php

declare(strict_types=1);

namespace App\Domain\Legal\Actions;

use App\Domain\Legal\Models\LegalDocumentVersion;
use App\Domain\Shared\Exceptions\DomainException;
use Illuminate\Database\Eloquent\Collection;

final readonly class EnsureRequiredLegalDocumentsAcceptedAction
{
    public function __construct(
        private ListRequiredLegalDocumentsAction $listRequiredLegalDocuments,
    ) {}

    /**
     * @param array<int,array<string,mixed>> $acceptedDocuments
     * @return Collection<int,LegalDocumentVersion>
     */
    public function execute(string $context, array $acceptedDocuments): Collection
    {
        $requiredVersions = $this->listRequiredLegalDocuments->execute($context);
        $acceptedByCode = [];

        foreach ($acceptedDocuments as $acceptedDocument) {
            if (! is_array($acceptedDocument)) {
                continue;
            }

            $code = trim((string) ($acceptedDocument['code'] ?? ''));
            if ($code === '') {
                continue;
            }

            $acceptedByCode[$code] = [
                'version' => trim((string) ($acceptedDocument['version'] ?? '')),
                'content_hash' => trim((string) ($acceptedDocument['content_hash'] ?? '')),
            ];
        }

        foreach ($requiredVersions as $requiredVersion) {
            $documentCode = $requiredVersion->document->code;
            $accepted = $acceptedByCode[$documentCode] ?? null;

            if ($accepted === null) {
                throw new DomainException(
                    message: 'Required legal terms must be accepted before continuing.',
                    status: 422,
                    codeKey: 'legal.acceptance_required'
                );
            }

            if ($accepted['version'] !== $requiredVersion->version) {
                throw new DomainException(
                    message: 'Accepted legal terms version is no longer current.',
                    status: 422,
                    codeKey: 'legal.document_version_stale'
                );
            }

            if ($accepted['content_hash'] !== '' && $accepted['content_hash'] !== $requiredVersion->content_hash) {
                throw new DomainException(
                    message: 'Accepted legal terms content does not match the current version.',
                    status: 422,
                    codeKey: 'legal.document_hash_mismatch'
                );
            }
        }

        return $requiredVersions;
    }
}
