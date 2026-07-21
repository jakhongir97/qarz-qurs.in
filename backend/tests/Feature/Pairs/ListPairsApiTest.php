<?php

declare(strict_types=1);

namespace Tests\Feature\Pairs;

use App\Domain\Obligations\Enums\ObligationSourceTypeEnum;
use App\Domain\Obligations\Enums\ObligationStatusEnum;
use App\Domain\Obligations\Models\Obligation;
use App\Domain\Obligations\Models\ObligationPayment;
use App\Domain\Obligations\Models\ObligationPaymentAllocation;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Shared\Enums\CurrencyCodeEnum;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Users\Models\User;
use Illuminate\Database\Events\QueryExecuted;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

final class ListPairsApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_list_pairs_batches_current_user_balances_for_every_returned_pair(): void
    {
        config()->set('currency.default_code', CurrencyCodeEnum::UZS->value);
        config()->set('currency.fx.provider', 'static');

        $actor = User::factory()->create();
        $firstOther = User::factory()->create();
        $secondOther = User::factory()->create();
        $pairWhereActorOwes = $this->createPair($actor, $firstOther);
        $pairWhereActorTakes = $this->createPair($actor, $secondOther);

        $owes = $this->createObligation(
            pair: $pairWhereActorOwes,
            debtor: $actor,
            creditor: $firstOther,
            amountMinor: 12_345,
            sourceId: 1,
        );
        $payment = ObligationPayment::query()->create([
            'scope_type' => ScopeTypeEnum::PAIR->value,
            'scope_id' => (int) $pairWhereActorOwes->id,
            'payer_id' => (int) $actor->id,
            'amount' => 2_345,
            'paid_at' => now(),
        ]);
        ObligationPaymentAllocation::query()->create([
            'payment_id' => (int) $payment->id,
            'obligation_id' => (int) $owes->id,
            'amount' => 2_345,
        ]);

        $this->createObligation(
            pair: $pairWhereActorTakes,
            debtor: $secondOther,
            creditor: $actor,
            amountMinor: 9_876,
            sourceId: 2,
        );
        $this->createObligation(
            pair: $pairWhereActorOwes,
            debtor: $actor,
            creditor: $firstOther,
            amountMinor: 50_000,
            sourceId: 3,
            status: ObligationStatusEnum::SETTLED,
        );

        Sanctum::actingAs($actor);
        $queries = [];
        DB::listen(static function (QueryExecuted $query) use (&$queries): void {
            $queries[] = $query->sql;
        });

        $response = $this->getJson('/api/pairs?per_page=100');

        $response->assertOk()->assertJsonCount(2, 'data');
        $pairsById = collect($response->json('data'))->keyBy('id');
        $owesRow = $pairsById->get((int) $pairWhereActorOwes->id);
        $takesRow = $pairsById->get((int) $pairWhereActorTakes->id);

        $this->assertIsArray($owesRow);
        $this->assertSame('100.00', $owesRow['current_user_owes_sum']);
        $this->assertSame('0.00', $owesRow['current_user_takes_sum']);
        $this->assertSame(['UZS' => '100.00'], $owesRow['current_user_owes_by_currency']);
        $this->assertSame([], $owesRow['current_user_takes_by_currency']);

        $this->assertIsArray($takesRow);
        $this->assertSame('0.00', $takesRow['current_user_owes_sum']);
        $this->assertSame('98.76', $takesRow['current_user_takes_sum']);
        $this->assertSame([], $takesRow['current_user_owes_by_currency']);
        $this->assertSame(['UZS' => '98.76'], $takesRow['current_user_takes_by_currency']);

        $balanceQueries = array_filter(
            $queries,
            static fn (string $sql): bool => preg_match(
                '/\bfrom\s+[`"]?obligations[`"]?\s+(?:as\s+)?[`"]?o[`"]?/i',
                $sql,
            ) === 1,
        );
        $this->assertCount(1, $balanceQueries, implode("\n", $queries));
    }

    private function createPair(User $first, User $second): Pair
    {
        return Pair::query()->create([
            'user_min_id' => min((int) $first->id, (int) $second->id),
            'user_max_id' => max((int) $first->id, (int) $second->id),
        ]);
    }

    private function createObligation(
        Pair $pair,
        User $debtor,
        User $creditor,
        int $amountMinor,
        int $sourceId,
        ObligationStatusEnum $status = ObligationStatusEnum::OPEN,
    ): Obligation {
        return Obligation::query()->create([
            'scope_type' => ScopeTypeEnum::PAIR,
            'scope_id' => (int) $pair->id,
            'source_type' => ObligationSourceTypeEnum::EXPENSE,
            'source_id' => $sourceId,
            'creditor_id' => (int) $creditor->id,
            'debtor_id' => (int) $debtor->id,
            'amount' => $amountMinor,
            'currency_code' => CurrencyCodeEnum::UZS,
            'status' => $status,
        ]);
    }
}
