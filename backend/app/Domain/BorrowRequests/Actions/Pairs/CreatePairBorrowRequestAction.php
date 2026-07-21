<?php

declare(strict_types=1);

namespace App\Domain\BorrowRequests\Actions\Pairs;

use App\Domain\BorrowRequests\Actions\RecordBorrowRequestEventAction;
use App\Domain\BorrowRequests\Enums\BorrowRequestStatusEnum;
use App\Domain\BorrowRequests\Models\BorrowRequest;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Shared\Actions\BroadcastScopeUpdateAction;
use App\Domain\Shared\Enums\CurrencyCodeEnum;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;
use App\Domain\Shared\Support\Money;
use Illuminate\Support\Facades\DB;

final readonly class CreatePairBorrowRequestAction
{
    public function __construct(
        private BroadcastScopeUpdateAction $broadcastScopeUpdate,
        private RecordBorrowRequestEventAction $recordEvent,
    ) {
    }

    public function execute(
        Pair $pair,
        int $actorId,
        string $title,
        string $amount,
        ?string $note = null,
        CurrencyCodeEnum $currencyCode = CurrencyCodeEnum::UZS,
    ): BorrowRequest {
        if (! $pair->hasUser($actorId)) {
            throw new DomainException(
                message: 'You are not a member of this pair.',
                status: 403,
                codeKey: 'pair.not_member'
            );
        }

        if (Money::toMinor($amount) <= 0) {
            throw new DomainException(
                message: 'Amount must be greater than zero.',
                status: 422,
                codeKey: 'borrow_request.amount_invalid'
            );
        }

        $borrowerId = $actorId;
        $lenderId = $pair->otherUserId($actorId);

        /** @var BorrowRequest $borrowRequest */
        $borrowRequest = DB::transaction(function () use ($pair, $actorId, $borrowerId, $lenderId, $title, $amount, $note, $currencyCode): BorrowRequest {
            /** @var BorrowRequest $created */
            $created = BorrowRequest::query()->create([
                'pair_id' => (int) $pair->id,
                'creator_id' => $actorId,
                'borrower_id' => $borrowerId,
                'lender_id' => $lenderId,
                'title' => $title,
                'note' => $note,
                'amount' => Money::normalizeDecimal($amount),
                'currency_code' => $currencyCode,
                'status' => BorrowRequestStatusEnum::PENDING,
            ]);

            $this->recordEvent->execute(
                borrowRequestId: (int) $created->id,
                actorId: $actorId,
                type: 'borrow_request.created',
                payload: [
                    'status' => (int) $created->status->value,
                    'amount' => (string) $created->amount,
                    'currency_code' => (string) $created->currency_code->value,
                ],
            );

            return $created;
        });

        $this->broadcastScopeUpdate->execute(
            scopeType: ScopeTypeEnum::PAIR,
            scopeId: (int) $pair->id,
            actorId: $actorId,
            type: 'borrow_request.created',
            entityType: 'borrow_request',
            entityId: (int) $borrowRequest->id,
            payload: [
                'status' => (int) $borrowRequest->status->value,
                'amount' => (string) $borrowRequest->amount,
                'currency_code' => (string) $borrowRequest->currency_code->value,
            ],
        );

        return $borrowRequest->refresh();
    }
}
