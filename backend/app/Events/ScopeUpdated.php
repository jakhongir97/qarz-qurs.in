<?php

declare(strict_types=1);

namespace App\Events;

use App\Domain\Shared\Enums\ScopeTypeEnum;
use Illuminate\Broadcasting\InteractsWithSockets;
use Illuminate\Broadcasting\PrivateChannel;
use Illuminate\Contracts\Broadcasting\ShouldBroadcastNow;
use Illuminate\Foundation\Events\Dispatchable;
use Illuminate\Queue\SerializesModels;

final class ScopeUpdated implements ShouldBroadcastNow
{
    use Dispatchable;
    use InteractsWithSockets;
    use SerializesModels;

    /**
     * @param array<string, mixed> $payload
     */
    public function __construct(
        public int $recipientUserId,
        public string $type,
        public ScopeTypeEnum $scopeType,
        public int $scopeId,
        public int $actorId,
        public ?string $entityType = null,
        public ?int $entityId = null,
        public array $payload = [],
        public ?string $at = null,
    ) {
        $this->at ??= now()->toIso8601String();
    }

    public function broadcastOn(): PrivateChannel
    {
        return new PrivateChannel('App.Models.User.' . $this->recipientUserId);
    }

    public function broadcastAs(): string
    {
        return 'scope.updated';
    }

    /**
     * @return array<string, mixed>
     */
    public function broadcastWith(): array
    {
        return [
            'type' => $this->type,
            'scope_type' => match ($this->scopeType) {
                ScopeTypeEnum::GROUP => 'group',
                ScopeTypeEnum::PAIR => 'pair',
            },
            'scope_type_value' => $this->scopeType->value,
            'scope_id' => $this->scopeId,
            'actor_id' => $this->actorId,
            'entity_type' => $this->entityType,
            'entity_id' => $this->entityId,
            'payload' => $this->payload,
            'at' => $this->at,
        ];
    }
}
