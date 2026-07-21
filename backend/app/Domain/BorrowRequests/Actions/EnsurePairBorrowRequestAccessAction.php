<?php

declare(strict_types=1);

namespace App\Domain\BorrowRequests\Actions;

use App\Domain\BorrowRequests\Models\BorrowRequest;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Shared\Exceptions\DomainException;

final readonly class EnsurePairBorrowRequestAccessAction
{
    public function execute(Pair $pair, BorrowRequest $borrowRequest, int $actorId): void
    {
        if (! $pair->hasUser($actorId)) {
            throw new DomainException(
                message: 'You are not a member of this pair.',
                status: 403,
                codeKey: 'pair.not_member'
            );
        }

        if ((int) $borrowRequest->pair_id !== (int) $pair->id) {
            throw new DomainException(
                message: 'Borrow request does not belong to this pair.',
                status: 404,
                codeKey: 'pair.borrow_request_not_found'
            );
        }
    }
}
