<?php

declare(strict_types=1);

namespace App\Domain\Shared\Actions;

use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Events\ScopeUpdated;
use App\Jobs\SendScopePushNotificationJob;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\DB;
use Throwable;

final readonly class BroadcastScopeUpdateAction
{
    public function __construct(
        private ResolveScopeRecipientUserIdsAction $resolveScopeRecipientUserIds,
    ) {
    }

    /**
     * @param array<string, mixed> $payload
     */
    public function execute(
        ScopeTypeEnum $scopeType,
        int $scopeId,
        int $actorId,
        string $type,
        ?string $entityType = null,
        ?int $entityId = null,
        array $payload = [],
    ): void {
        $recipientUserIds = $this->resolveScopeRecipientUserIds->execute(
            scopeType: $scopeType,
            scopeId: $scopeId,
        );

        if ($recipientUserIds === []) {
            return;
        }

        $pushDriver = (string) config('push.driver', 'null');
        $shouldDispatchPushJob = $pushDriver !== 'null';
        $pushRecipientUserIds = array_values(array_filter(
            $recipientUserIds,
            static fn (int $recipientUserId): bool => $recipientUserId !== $actorId
        ));
        $at = now()->toIso8601String();

        DB::afterCommit(function () use (
            $recipientUserIds,
            $pushRecipientUserIds,
            $shouldDispatchPushJob,
            $type,
            $scopeType,
            $scopeId,
            $actorId,
            $entityType,
            $entityId,
            $payload,
            $at
        ): void {
            foreach ($recipientUserIds as $recipientUserId) {
                try {
                    event(new ScopeUpdated(
                        recipientUserId: (int) $recipientUserId,
                        type: $type,
                        scopeType: $scopeType,
                        scopeId: $scopeId,
                        actorId: $actorId,
                        entityType: $entityType,
                        entityId: $entityId,
                        payload: $payload,
                        at: $at,
                    ));
                } catch (Throwable $e) {
                    Log::warning('Realtime scope update dispatch failed.', [
                        'recipient_user_id' => (int) $recipientUserId,
                        'type' => $type,
                        'scope_type' => $scopeType->value,
                        'scope_id' => $scopeId,
                        'error' => $e->getMessage(),
                    ]);
                }

                if (! $shouldDispatchPushJob || ! in_array((int) $recipientUserId, $pushRecipientUserIds, true)) {
                    continue;
                }

                try {
                    SendScopePushNotificationJob::dispatch(
                        recipientUserId: (int) $recipientUserId,
                        type: $type,
                        scopeType: $scopeType->value,
                        scopeId: $scopeId,
                        actorId: $actorId,
                        entityType: $entityType,
                        entityId: $entityId,
                        payload: $payload,
                        at: $at,
                    );
                } catch (Throwable $e) {
                    Log::warning('Push notification job dispatch failed.', [
                        'recipient_user_id' => (int) $recipientUserId,
                        'type' => $type,
                        'scope_type' => $scopeType->value,
                        'scope_id' => $scopeId,
                        'error' => $e->getMessage(),
                    ]);
                }
            }
        });
    }
}
