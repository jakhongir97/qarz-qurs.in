<?php

declare(strict_types=1);

namespace App\Http\Controllers\Admin\Api;

use App\Domain\Legal\Actions\ActivateLegalDocumentAction;
use App\Domain\Legal\Actions\SyncLegalDocumentsFromConfigAction;
use App\Domain\Legal\Models\LegalAcceptance;
use App\Domain\Legal\Models\LegalDocument;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

final class ListLegalDocumentsController extends Controller
{
    public function __construct(
        private readonly SyncLegalDocumentsFromConfigAction $syncLegalDocuments,
    ) {}

    public function __invoke(): JsonResponse
    {
        if (! Schema::hasTable('legal_documents')) {
            return response()->json([
                'data' => [
                    'contexts' => [],
                    'documents' => [],
                ],
            ]);
        }

        $this->syncLegalDocuments->execute();
        $activeDocumentCode = $this->activeDocumentCode();

        $acceptanceCounts = LegalAcceptance::query()
            ->join('legal_document_versions', 'legal_document_versions.id', '=', 'legal_acceptances.legal_document_version_id')
            ->select('legal_document_versions.legal_document_id', DB::raw('count(*) as aggregate'))
            ->groupBy('legal_document_versions.legal_document_id')
            ->pluck('aggregate', 'legal_document_versions.legal_document_id')
            ->mapWithKeys(fn ($count, $documentId): array => [(int) $documentId => (int) $count]);

        $documents = LegalDocument::query()
            ->with([
                'currentVersion',
                'versions' => static fn ($query) => $query
                    ->withCount('acceptances')
                    ->orderByDesc('is_current')
                    ->orderByDesc('published_at')
                    ->orderByDesc('id'),
            ])
            ->orderBy('code')
            ->get()
            ->map(fn (LegalDocument $document): array => [
                'id' => $document->id,
                'code' => $document->code,
                'type' => $document->type,
                'title' => $document->title,
                'description' => $document->description,
                'is_active' => $document->active_slot === ActivateLegalDocumentAction::ACTIVE_SLOT,
                'required_contexts' => $this->requiredContextsFor($document->code, $activeDocumentCode),
                'acceptance_count' => $acceptanceCounts->get($document->id, 0),
                'current_version' => $document->currentVersion === null ? null : [
                    ...$document->currentVersion->publicPayload(),
                    'id' => $document->currentVersion->id,
                    'download_url' => $this->downloadUrl($document->currentVersion->id),
                ],
                'versions' => $document->versions->map(fn ($version): array => [
                    'id' => $version->id,
                    'version' => $version->version,
                    'title' => $version->title,
                    'content_hash' => $version->content_hash,
                    'download_url' => $this->downloadUrl($version->id),
                    'is_current' => $version->is_current,
                    'requires_reacceptance' => $version->requires_reacceptance,
                    'published_at' => $version->published_at?->toIso8601String(),
                    'effective_at' => $version->effective_at?->toIso8601String(),
                    'acceptance_count' => (int) $version->acceptances_count,
                ])->values(),
            ])
            ->values();

        return response()->json([
            'data' => [
                'contexts' => $this->contexts($activeDocumentCode),
                'documents' => $documents,
            ],
        ]);
    }

    /**
     * @return array<int,array{name:string,required_documents:array<int,string>}>
     */
    private function contexts(?string $activeDocumentCode): array
    {
        return collect(config('legal.contexts', []))
            ->map(function (mixed $context, string $name) use ($activeDocumentCode): array {
                $configured = array_values((array) data_get($context, 'required_documents', []));

                return [
                    'name' => $name,
                    'required_documents' => $configured === [] || $activeDocumentCode === null
                        ? $configured
                        : [$activeDocumentCode],
                ];
            })
            ->values()
            ->all();
    }

    /**
     * @return array<int,string>
     */
    private function requiredContextsFor(string $documentCode, ?string $activeDocumentCode): array
    {
        return collect($this->contexts($activeDocumentCode))
            ->filter(fn (array $context): bool => in_array($documentCode, $context['required_documents'], true))
            ->pluck('name')
            ->values()
            ->all();
    }

    private function activeDocumentCode(): ?string
    {
        return LegalDocument::query()
            ->where('active_slot', ActivateLegalDocumentAction::ACTIVE_SLOT)
            ->value('code');
    }

    private function downloadUrl(int $versionId): string
    {
        return route('admin.api.legal-documents.download', ['legalDocumentVersion' => $versionId]);
    }
}
