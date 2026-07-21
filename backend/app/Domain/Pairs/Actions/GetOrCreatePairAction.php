<?php

declare(strict_types=1);

namespace App\Domain\Pairs\Actions;

use App\Domain\Contacts\Actions\ResolveFinancialCounterpartyIdsAction;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Shared\Exceptions\DomainException;
use Illuminate\Support\Facades\DB;

final readonly class GetOrCreatePairAction
{
    public function __construct(
        private ResolveFinancialCounterpartyIdsAction $resolveCounterparties,
    ) {}

    public function execute(int $userAId, int $userBId): Pair
    {
        $min = min($userAId, $userBId);
        $max = max($userAId, $userBId);

        return DB::transaction(function () use ($userAId, $userBId, $min, $max): Pair {
            /** @var Pair|null $pair */
            $pair = Pair::query()
                ->where('user_min_id', $min)
                ->where('user_max_id', $max)
                ->lockForUpdate()
                ->first();

            if ($pair !== null) {
                return $pair;
            }

            // A synchronized outbound contact is enough to open a pair chat; every financial
            // record still requires the counterparty's explicit participant decision.
            if ($this->resolveCounterparties->execute($userAId, [$userBId], requireReciprocal: false) !== [$userBId]) {
                throw new DomainException(
                    message: 'User is not an eligible contact.',
                    status: 403,
                    codeKey: 'financial_counterparty.not_authorized'
                );
            }

            return Pair::query()->create([
                'user_min_id' => $min,
                'user_max_id' => $max,
            ]);
        });
    }
}
