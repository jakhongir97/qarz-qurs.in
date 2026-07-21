<?php

declare(strict_types=1);

namespace App\Domain\BorrowRequests\Actions\Pairs;

use App\Domain\BorrowRequests\Models\BorrowRequest;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Shared\Exceptions\DomainException;
use Illuminate\Database\Eloquent\Collection;

final readonly class ListPairBorrowRequestsAction
{
    /**
     * @return Collection<int, BorrowRequest>
     */
    public function execute(Pair $pair, int $actorId): Collection
    {
        if (! $pair->hasUser($actorId)) {
            throw new DomainException(
                message: 'You are not a member of this pair.',
                status: 403,
                codeKey: 'pair.not_member'
            );
        }

        return BorrowRequest::query()
            ->where('pair_id', (int) $pair->id)
            ->latest('id')
            ->get();
    }
}
