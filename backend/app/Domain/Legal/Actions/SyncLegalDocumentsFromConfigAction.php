<?php

declare(strict_types=1);

namespace App\Domain\Legal\Actions;

use App\Domain\Legal\Models\LegalDocument;
use App\Domain\Legal\Models\LegalDocumentVersion;
use App\Domain\Shared\Exceptions\DomainException;
use Illuminate\Support\Arr;

final class SyncLegalDocumentsFromConfigAction
{
    public function __construct(
        private readonly ActivateLegalDocumentAction $activateLegalDocument,
    ) {}

    public function execute(): void
    {
        $documents = config('legal.documents', []);
        if (! is_array($documents)) {
            return;
        }

        $preferredActiveCode = null;

        foreach ($documents as $fallbackCode => $documentConfig) {
            if (! is_array($documentConfig)) {
                continue;
            }

            $code = trim((string) ($documentConfig['code'] ?? $fallbackCode));
            if ($code === '') {
                continue;
            }

            $version = trim((string) ($documentConfig['version'] ?? ''));
            $body = (string) ($documentConfig['body'] ?? '');
            if ($version === '' || trim($body) === '') {
                throw new DomainException(
                    message: 'Legal document configuration is incomplete.',
                    status: 500,
                    codeKey: 'legal.document_config_invalid'
                );
            }

            if (($documentConfig['active'] ?? false) === true && $preferredActiveCode === null) {
                $preferredActiveCode = $code;
            }

            /** @var LegalDocument $document */
            $document = LegalDocument::query()->updateOrCreate(
                ['code' => $code],
                [
                    'type' => (string) ($documentConfig['type'] ?? 'terms'),
                    'title' => (string) ($documentConfig['title'] ?? $code),
                    'description' => $documentConfig['description'] ?? null,
                ]
            );

            $summary = Arr::where(
                (array) ($documentConfig['summary'] ?? []),
                static fn (mixed $value): bool => is_string($value) && trim($value) !== ''
            );
            $summary = array_values($summary);

            $versionPayload = [
                'version' => $version,
                'title' => (string) ($documentConfig['title'] ?? $document->title),
                'summary' => $summary,
                'acceptance_text' => $documentConfig['acceptance_text'] ?? null,
                'body_format' => (string) ($documentConfig['body_format'] ?? 'markdown'),
                'body' => $body,
            ];
            $contentHash = $this->contentHash($versionPayload);

            /** @var LegalDocumentVersion|null $existingVersion */
            $existingVersion = LegalDocumentVersion::query()
                ->where('legal_document_id', $document->id)
                ->where('version', $version)
                ->first();

            if ($existingVersion && $existingVersion->content_hash !== $contentHash) {
                throw new DomainException(
                    message: 'Legal document content changed without a version bump.',
                    status: 500,
                    codeKey: 'legal.document_version_content_changed'
                );
            }

            LegalDocumentVersion::query()
                ->where('legal_document_id', $document->id)
                ->where('version', '!=', $version)
                ->where('is_current', true)
                ->update(['is_current' => false]);

            LegalDocumentVersion::query()->updateOrCreate(
                [
                    'legal_document_id' => $document->id,
                    'version' => $version,
                ],
                [
                    ...$versionPayload,
                    'content_hash' => $contentHash,
                    'is_current' => true,
                    'requires_reacceptance' => (bool) ($documentConfig['requires_reacceptance'] ?? true),
                    'effective_at' => $documentConfig['effective_at'] ?? $existingVersion?->effective_at,
                    'published_at' => $documentConfig['published_at'] ?? $existingVersion?->published_at ?? now(),
                ]
            );
        }

        $this->ensureOneActiveTermsDocument($preferredActiveCode);
    }

    private function ensureOneActiveTermsDocument(?string $preferredActiveCode): void
    {
        if (LegalDocument::query()->where('active_slot', ActivateLegalDocumentAction::ACTIVE_SLOT)->exists()) {
            return;
        }

        $fallbackCode = $preferredActiveCode ?? $this->firstRequiredConfiguredDocumentCode();

        /** @var LegalDocument|null $document */
        $document = LegalDocument::query()
            ->when($fallbackCode !== null, static fn ($query) => $query->where('code', $fallbackCode))
            ->whereHas('currentVersion')
            ->first();

        if ($document === null) {
            /** @var LegalDocument|null $document */
            $document = LegalDocument::query()
                ->whereHas('currentVersion')
                ->orderBy('id')
                ->first();
        }

        if ($document !== null) {
            $this->activateLegalDocument->execute($document);
        }
    }

    private function firstRequiredConfiguredDocumentCode(): ?string
    {
        foreach ((array) config('legal.contexts', []) as $context) {
            $requiredDocuments = (array) data_get($context, 'required_documents', []);

            foreach ($requiredDocuments as $code) {
                $code = trim((string) $code);

                if ($code !== '') {
                    return $code;
                }
            }
        }

        return null;
    }

    /**
     * @param  array<string,mixed>  $payload
     */
    private function contentHash(array $payload): string
    {
        $encoded = json_encode($payload, JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE);
        if (! is_string($encoded)) {
            throw new DomainException(
                message: 'Could not hash legal document content.',
                status: 500,
                codeKey: 'legal.document_hash_failed'
            );
        }

        return hash('sha256', $encoded);
    }
}
