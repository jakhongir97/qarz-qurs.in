<?php

declare(strict_types=1);

namespace App\Http\Controllers\Admin\Api;

use App\Domain\Legal\Actions\ActivateLegalDocumentAction;
use App\Domain\Legal\Models\LegalDocument;
use App\Domain\Legal\Models\LegalDocumentVersion;
use App\Domain\Shared\Exceptions\DomainException;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Arr;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Illuminate\Validation\Rule;

final class StoreLegalDocumentController extends Controller
{
    public function __construct(
        private readonly ActivateLegalDocumentAction $activateLegalDocument,
    ) {}

    public function __invoke(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'title' => ['required', 'string', 'max:255'],
            'version' => ['required', 'string', 'max:64'],
            'type' => ['nullable', 'string', Rule::in(['public_offer'])],
            'acceptance_text' => ['nullable', 'string', 'max:1000'],
            'summary' => ['nullable', 'string', 'max:3000'],
            'body' => ['required', 'string', 'min:20'],
            'activate' => ['sometimes', 'boolean'],
        ]);

        $document = DB::transaction(function () use ($validated): LegalDocument {
            $code = $this->uniqueCode((string) $validated['title']);

            /** @var LegalDocument $document */
            $document = LegalDocument::query()->create([
                'code' => $code,
                'type' => (string) ($validated['type'] ?? 'public_offer'),
                'title' => (string) $validated['title'],
                'description' => null,
                'active_slot' => null,
            ]);

            $versionPayload = [
                'version' => (string) $validated['version'],
                'title' => (string) $validated['title'],
                'summary' => $this->summaryLines((string) ($validated['summary'] ?? '')),
                'acceptance_text' => $validated['acceptance_text'] ?? null,
                'body_format' => 'markdown',
                'body' => (string) $validated['body'],
            ];

            LegalDocumentVersion::query()->create([
                'legal_document_id' => $document->id,
                ...$versionPayload,
                'content_hash' => $this->contentHash($versionPayload),
                'is_current' => true,
                'requires_reacceptance' => true,
                'published_at' => now(),
            ]);

            return $document;
        });

        if (($validated['activate'] ?? false) === true || ! LegalDocument::query()->where('active_slot', ActivateLegalDocumentAction::ACTIVE_SLOT)->exists()) {
            $document = $this->activateLegalDocument->execute($document);
        }

        return response()->json([
            'data' => [
                'id' => $document->id,
                'code' => $document->code,
                'is_active' => $document->active_slot === ActivateLegalDocumentAction::ACTIVE_SLOT,
            ],
        ], 201);
    }

    private function uniqueCode(string $title): string
    {
        $base = Str::limit(Str::slug($title, '_'), 48, '');
        if ($base === '') {
            $base = 'terms';
        }

        $code = $base;

        while (LegalDocument::query()->where('code', $code)->exists()) {
            $code = Str::limit($base, 40, '').'_'.Str::lower(Str::random(6));
        }

        return $code;
    }

    /**
     * @return array<int,string>
     */
    private function summaryLines(string $summary): array
    {
        $lines = array_values(Arr::where(
            preg_split('/\R/', $summary) ?: [],
            static fn (mixed $line): bool => is_string($line) && trim($line) !== ''
        ));

        return array_map(static fn (string $line): string => trim($line), $lines);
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
