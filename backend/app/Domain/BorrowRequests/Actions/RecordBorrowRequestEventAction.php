<?php

declare(strict_types=1);

namespace App\Domain\BorrowRequests\Actions;

use App\Domain\BorrowRequests\Models\BorrowRequestEvent;

final readonly class RecordBorrowRequestEventAction
{
    /**
     * @param array<string, mixed> $payload
     */
    public function execute(int $borrowRequestId, ?int $actorId, string $type, array $payload = []): BorrowRequestEvent
    {
        /** @var BorrowRequestEvent $event */
        $event = BorrowRequestEvent::query()->create([
            'borrow_request_id' => $borrowRequestId,
            'actor_id' => $actorId,
            'type' => $type,
            'payload' => $payload === [] ? null : $payload,
        ]);

        return $event;
    }
}
