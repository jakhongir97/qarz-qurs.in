<?php

declare(strict_types=1);

namespace App\Domain\Obligations\Actions;

use App\Domain\Obligations\Models\ObligationAcceptanceSnapshot;
use App\Domain\Shared\Exceptions\DomainException;

final class RecordObligationAcceptanceSnapshotAction
{
    /**
     * @param array<string,mixed> $document
     * @param array<string,mixed> $metadata
     */
    public function execute(array $document, int $actorId, array $metadata = []): ObligationAcceptanceSnapshot
    {
        $hash = (string) ($document['content_hash'] ?? '');
        if ($hash === '') {
            throw new DomainException(
                message: 'Accepted obligation document is missing a content hash.',
                status: 422,
                codeKey: 'obligation_acceptance.document_hash_missing'
            );
        }

        /** @var ObligationAcceptanceSnapshot|null $existing */
        $existing = ObligationAcceptanceSnapshot::query()
            ->where('source_type', (int) $document['source_type'])
            ->where('source_id', (int) $document['source_id'])
            ->where('participant_user_id', (int) $document['participant_user_id'])
            ->first();

        if ($existing instanceof ObligationAcceptanceSnapshot) {
            if (! hash_equals((string) $existing->document_hash, $hash)) {
                throw new DomainException(
                    message: 'This obligation was already accepted with a different document.',
                    status: 409,
                    codeKey: 'obligation_acceptance.document_already_accepted'
                );
            }

            return $existing;
        }

        /** @var ObligationAcceptanceSnapshot $snapshot */
        $snapshot = ObligationAcceptanceSnapshot::query()->create([
            'scope_type' => (int) $document['scope_type'],
            'scope_id' => (int) $document['scope_id'],
            'source_type' => (int) $document['source_type'],
            'source_id' => (int) $document['source_id'],
            'participant_user_id' => (int) $document['participant_user_id'],
            'accepted_by_user_id' => $actorId,
            'document_version' => (string) $document['version'],
            'document_title' => (string) $document['title'],
            'acceptance_text' => (string) $document['acceptance_text'],
            'document_payload' => $document,
            'document_hash' => $hash,
            'accepted_at' => now(),
            'ip_address' => $metadata['ip_address'] ?? null,
            'user_agent' => $metadata['user_agent'] ?? null,
            'device_id' => $metadata['device_id'] ?? null,
            'app_version' => $metadata['app_version'] ?? null,
            'locale' => $metadata['locale'] ?? null,
        ]);

        return $snapshot;
    }
}
