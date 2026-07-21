<?php

declare(strict_types=1);

namespace App\Domain\Legal\Actions;

use App\Domain\Legal\Models\LegalDocumentVersion;
use App\Domain\Shared\Exceptions\DomainException;
use Illuminate\Database\Eloquent\Collection;

final readonly class ListRequiredLegalDocumentsAction
{
    public function __construct(
        private SyncLegalDocumentsFromConfigAction $syncLegalDocuments,
    ) {}

    /**
     * @return Collection<int,LegalDocumentVersion>
     */
    public function execute(string $context): Collection
    {
        $context = trim($context);
        $requiredCodes = config('legal.contexts.'.$context.'.required_documents');
        if (! is_array($requiredCodes) || $requiredCodes === []) {
            throw new DomainException(
                message: 'Legal document context is not configured.',
                status: 422,
                codeKey: 'legal.context_invalid'
            );
        }

        $requiredCodes = array_values(array_filter(
            array_map(static fn (mixed $code): string => trim((string) $code), $requiredCodes),
            static fn (string $code): bool => $code !== ''
        ));

        $this->syncLegalDocuments->execute();

        /** @var LegalDocumentVersion|null $activeVersion */
        $activeVersion = LegalDocumentVersion::query()
            ->with('document')
            ->where('is_current', true)
            ->whereHas('document', static function ($query): void {
                $query->where('active_slot', ActivateLegalDocumentAction::ACTIVE_SLOT);
            })
            ->first();

        if ($activeVersion !== null) {
            /** @var Collection<int,LegalDocumentVersion> $collection */
            $collection = new Collection([$activeVersion]);

            return $collection;
        }

        /** @var Collection<int,LegalDocumentVersion> $versions */
        $versions = LegalDocumentVersion::query()
            ->with('document')
            ->where('is_current', true)
            ->whereHas('document', static function ($query) use ($requiredCodes): void {
                $query->whereIn('code', $requiredCodes);
            })
            ->get();

        $order = array_flip($requiredCodes);

        return $versions
            ->sortBy(static fn (LegalDocumentVersion $version): int => (int) ($order[$version->document->code] ?? 999))
            ->values();
    }
}
