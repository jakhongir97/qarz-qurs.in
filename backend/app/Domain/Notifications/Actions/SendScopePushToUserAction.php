<?php

declare(strict_types=1);

namespace App\Domain\Notifications\Actions;

use App\Domain\Notifications\Contracts\PushGateway;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Users\Enums\UserStatusEnum;
use App\Domain\Users\Models\User;
use App\Domain\Users\Models\UserDevice;
use Illuminate\Support\Facades\Log;

final readonly class SendScopePushToUserAction
{
    public function __construct(
        private PushGateway $pushGateway,
        private BuildScopePushMessageAction $buildScopePushMessage,
    ) {
    }

    /**
     * @param array<string, mixed> $payload
     */
    public function execute(
        int $recipientUserId,
        string $type,
        ScopeTypeEnum $scopeType,
        int $scopeId,
        int $actorId,
        ?string $entityType = null,
        ?int $entityId = null,
        array $payload = [],
        ?string $at = null,
    ): void {
        if ($recipientUserId === $actorId) {
            return;
        }

        if (! User::query()
            ->whereKey($recipientUserId)
            ->where('status', UserStatusEnum::ACTIVE)
            ->exists()) {
            return;
        }

        $devices = UserDevice::query()
            ->where('user_id', $recipientUserId)
            ->where('platform', 'ios')
            ->where('is_active', true)
            ->get();

        if ($devices->isEmpty()) {
            return;
        }

        $message = $this->buildScopePushMessage->execute(
            type: $type,
            scopeType: $scopeType,
            scopeId: $scopeId,
            actorId: $actorId,
            entityType: $entityType,
            entityId: $entityId,
            payload: $payload,
            at: $at,
        );

        foreach ($devices as $device) {
            $result = $this->pushGateway->send($device, $message);

            if (($result['deactivate'] ?? false) === true) {
                $device->is_active = false;
                $device->save();
            }

            if (($result['success'] ?? false) !== true) {
                Log::warning('Push notification send failed.', [
                    'device_id' => (int) $device->id,
                    'user_id' => $recipientUserId,
                    'type' => $type,
                    'status' => $result['status'] ?? null,
                    'reason' => $result['reason'] ?? null,
                ]);
            }
        }
    }
}
