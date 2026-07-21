<?php

declare(strict_types=1);

namespace App\Jobs;

use App\Domain\Notifications\Actions\SendScopePushToUserAction;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use Illuminate\Bus\Queueable;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Foundation\Bus\Dispatchable;
use Illuminate\Queue\InteractsWithQueue;
use Illuminate\Queue\SerializesModels;

final class SendScopePushNotificationJob implements ShouldQueue
{
    use Dispatchable;
    use InteractsWithQueue;
    use Queueable;
    use SerializesModels;

    public int $tries = 3;

    /**
     * @param array<string, mixed> $payload
     */
    public function __construct(
        public int $recipientUserId,
        public string $type,
        public int $scopeType,
        public int $scopeId,
        public int $actorId,
        public ?string $entityType = null,
        public ?int $entityId = null,
        public array $payload = [],
        public ?string $at = null,
    ) {
    }

    public function handle(SendScopePushToUserAction $action): void
    {
        $action->execute(
            recipientUserId: $this->recipientUserId,
            type: $this->type,
            scopeType: ScopeTypeEnum::from($this->scopeType),
            scopeId: $this->scopeId,
            actorId: $this->actorId,
            entityType: $this->entityType,
            entityId: $this->entityId,
            payload: $this->payload,
            at: $this->at,
        );
    }
}
