<?php

declare(strict_types=1);

namespace App\Domain\BorrowRequests\Actions\Pairs;

use App\Domain\BorrowRequests\Actions\EnsurePairBorrowRequestAccessAction;
use App\Domain\BorrowRequests\Models\BorrowRequest;
use App\Domain\Pairs\Models\Pair;

final readonly class ShowPairBorrowRequestAction
{
    public function __construct(
        private EnsurePairBorrowRequestAccessAction $ensureAccess,
    ) {
    }

    public function execute(Pair $pair, BorrowRequest $borrowRequest, int $actorId): BorrowRequest
    {
        $this->ensureAccess->execute($pair, $borrowRequest, $actorId);

        return $borrowRequest;
    }
}
