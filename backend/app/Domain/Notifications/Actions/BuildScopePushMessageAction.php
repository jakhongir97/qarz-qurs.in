<?php

declare(strict_types=1);

namespace App\Domain\Notifications\Actions;

use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Users\Models\User;

final class BuildScopePushMessageAction
{
    /**
     * @param array<string, mixed> $payload
     * @return array<string, mixed>
     */
    public function execute(
        string $type,
        ScopeTypeEnum $scopeType,
        int $scopeId,
        int $actorId,
        ?string $entityType = null,
        ?int $entityId = null,
        array $payload = [],
        ?string $at = null,
    ): array {
        $actor = User::query()->find($actorId, ['id', 'first_name', 'last_name', 'phone']);
        $actorName = trim((string) ($actor?->first_name ?? '') . ' ' . (string) ($actor?->last_name ?? ''));
        if ($actorName === '') {
            $actorName = 'A member';
        }

        $body = match ($type) {
            'group.member_added' => $actorName . ' added a new member to the group.',
            'debt.created' => $actorName . ' created a debt.',
            'debt.finalized' => $actorName . ' finalized a debt.',
            'borrow_request.created' => $actorName . ' requested money.',
            'borrow_request.accepted' => $actorName . ' accepted a borrow request.',
            'borrow_request.rejected' => $actorName . ' rejected a borrow request.',
            'borrow_request.disbursement_started' => $actorName . ' started funding a borrow request.',
            'borrow_request.disbursement_cancelled' => $actorName . ' cancelled a borrow request funding attempt.',
            'borrow_request.cash_handed_over' => $actorName . ' marked cash as handed over.',
            'borrow_request.cash_receipt_disputed' => $actorName . ' disputed cash receipt.',
            'borrow_request.cash_receipt_timed_out' => 'Cash receipt confirmation timed out.',
            'borrow_request.funded' => $actorName . ' funded a borrow request.',
            'expense.created' => $actorName . ' created an expense.',
            'expense.finalized' => $actorName . ' finalized an expense.',
            'expense_bundle.created' => $actorName . ' created an expense bundle.',
            'expense_bundle.items_added' => $actorName . ' added expenses to a bundle.',
            'expense_bundle.finalized' => $actorName . ' finalized an expense bundle.',
            'payment.executed' => $actorName . ' made a payment.',
            default => 'There is a new update in your account.',
        };

        return [
            'title' => 'Qarz Qurs',
            'body' => $body,
            'sound' => 'default',
            'data' => [
                'type' => $type,
                'scope_type' => match ($scopeType) {
                    ScopeTypeEnum::GROUP => 'group',
                    ScopeTypeEnum::PAIR => 'pair',
                },
                'scope_type_value' => $scopeType->value,
                'scope_id' => $scopeId,
                'actor_id' => $actorId,
                'entity_type' => $entityType,
                'entity_id' => $entityId,
                'payload' => $payload,
                'at' => $at ?? now()->toIso8601String(),
            ],
        ];
    }
}
