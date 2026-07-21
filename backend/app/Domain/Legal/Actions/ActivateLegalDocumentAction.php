<?php

declare(strict_types=1);

namespace App\Domain\Legal\Actions;

use App\Domain\Legal\Models\LegalDocument;
use App\Domain\Shared\Exceptions\DomainException;
use Illuminate\Support\Facades\DB;

final readonly class ActivateLegalDocumentAction
{
    public const ACTIVE_SLOT = 'terms';

    public function execute(LegalDocument $document): LegalDocument
    {
        return DB::transaction(function () use ($document): LegalDocument {
            LegalDocument::query()->lockForUpdate()->get();

            /** @var LegalDocument $locked */
            $locked = LegalDocument::query()
                ->with('currentVersion')
                ->lockForUpdate()
                ->findOrFail($document->id);

            if ($locked->currentVersion === null) {
                throw new DomainException(
                    message: 'Terms must have a current version before activation.',
                    status: 422,
                    codeKey: 'legal.current_version_required'
                );
            }

            LegalDocument::query()
                ->where('active_slot', self::ACTIVE_SLOT)
                ->update(['active_slot' => null]);

            $locked->forceFill(['active_slot' => self::ACTIVE_SLOT])->save();

            return $locked->refresh();
        });
    }
}
