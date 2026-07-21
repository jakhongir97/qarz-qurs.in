<?php

declare(strict_types=1);

namespace App\Domain\Legal\Actions;

use App\Domain\Identity\Models\UserIdentityVerification;
use App\Domain\Legal\Models\LegalAcceptance;
use App\Domain\Legal\Models\LegalDocumentVersion;
use App\Domain\Users\Models\User;
use Illuminate\Database\Eloquent\Collection as EloquentCollection;
use Illuminate\Support\Collection;

final class RecordLegalAcceptancesAction
{
    /**
     * @param Collection<int,LegalDocumentVersion>|EloquentCollection<int,LegalDocumentVersion> $versions
     * @param array<string,mixed> $metadata
     * @return EloquentCollection<int,LegalAcceptance>
     */
    public function execute(
        iterable $versions,
        string $context,
        ?User $user = null,
        ?UserIdentityVerification $verification = null,
        array $metadata = [],
    ): EloquentCollection {
        $acceptedAt = now();
        $acceptances = new EloquentCollection();

        foreach ($versions as $version) {
            if (! $version instanceof LegalDocumentVersion) {
                continue;
            }

            /** @var LegalAcceptance $acceptance */
            $acceptance = LegalAcceptance::query()->create([
                'user_id' => $user?->id,
                'user_identity_verification_id' => $verification?->id,
                'legal_document_version_id' => $version->id,
                'context' => $context,
                'accepted_at' => $acceptedAt,
                'ip_address' => $metadata['ip_address'] ?? null,
                'user_agent' => $metadata['user_agent'] ?? null,
                'device_id' => $metadata['device_id'] ?? null,
                'app_version' => $metadata['app_version'] ?? null,
                'locale' => $metadata['locale'] ?? null,
                'content_hash' => $version->content_hash,
                'metadata' => $metadata['metadata'] ?? null,
            ]);

            $acceptances->push($acceptance->load('legalDocumentVersion.document'));
        }

        return $acceptances;
    }
}
