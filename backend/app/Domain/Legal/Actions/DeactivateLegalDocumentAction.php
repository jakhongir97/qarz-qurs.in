<?php

declare(strict_types=1);

namespace App\Domain\Legal\Actions;

use App\Domain\Legal\Models\LegalDocument;
use App\Domain\Shared\Exceptions\DomainException;
use Illuminate\Support\Facades\DB;

final readonly class DeactivateLegalDocumentAction
{
    public function __construct(
        private ActivateLegalDocumentAction $activateLegalDocument,
    ) {}

    public function execute(LegalDocument $document): LegalDocument
    {
        return DB::transaction(function () use ($document): LegalDocument {
            LegalDocument::query()->lockForUpdate()->get();

            /** @var LegalDocument $locked */
            $locked = LegalDocument::query()->lockForUpdate()->findOrFail($document->id);

            if ($locked->active_slot !== ActivateLegalDocumentAction::ACTIVE_SLOT) {
                return $locked;
            }

            /** @var LegalDocument|null $replacement */
            $replacement = LegalDocument::query()
                ->whereKeyNot($locked->id)
                ->whereHas('currentVersion')
                ->orderBy('id')
                ->first();

            if ($replacement === null) {
                throw new DomainException(
                    message: 'At least one terms document must remain active. Create or activate another terms document first.',
                    status: 422,
                    codeKey: 'legal.active_terms_required'
                );
            }

            return $this->activateLegalDocument->execute($replacement);
        });
    }
}
