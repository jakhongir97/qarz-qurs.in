<?php

declare(strict_types=1);

namespace Tests\Feature\Pairs;

use App\Domain\BorrowRequests\Enums\BorrowRequestStatusEnum;
use App\Domain\BorrowRequests\Models\BorrowRequest;
use App\Domain\Debts\Enums\DebtModeEnum;
use App\Domain\Debts\Enums\DebtStatusEnum;
use App\Domain\Debts\Models\Debt;
use App\Domain\Expenses\Enums\ExpenseStatusEnum;
use App\Domain\Expenses\Models\Expense;
use App\Domain\ObligationConsolidations\Enums\ObligationConsolidationStatusEnum;
use App\Domain\ObligationConsolidations\Models\ObligationConsolidationProposal;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Payments\Enums\CashPaymentRequestStatusEnum;
use App\Domain\Payments\Models\CashPaymentRequest;
use App\Domain\Shared\Enums\CurrencyCodeEnum;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Enums\SplitTypeEnum;
use App\Domain\Users\Models\User;
use Illuminate\Database\Events\QueryExecuted;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

final class PairHistoryApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_pair_history_returns_merged_items_for_all_statuses_with_pagination(): void
    {
        [$jamshiddin, $jaxongir, $pair] = $this->makePair();

        $expenseId = $this->expense($pair, $jamshiddin, now()->subMinutes(5));
        $debtId = $this->debt($pair, $jamshiddin, now()->subMinutes(4));
        $this->borrowRequest($pair, $jaxongir, $jamshiddin, now()->subMinutes(3));
        $this->consolidation($pair, $jaxongir, $jamshiddin, now()->subMinutes(2));
        $this->cashPaymentRequest($pair, $jaxongir, $jamshiddin, now()->subMinute());

        Sanctum::actingAs($jamshiddin);

        $firstPage = $this->getJson('/api/pairs/'.$pair->id.'/history?limit=3');

        $firstPage->assertOk()
            ->assertJsonPath('pair.id', $pair->id)
            ->assertJsonPath('due.total_due', '0.00')
            ->assertJsonPath('pagination.limit', 3)
            ->assertJsonPath('pagination.has_more', true)
            ->assertJsonPath('pagination.total', 5)
            ->assertJsonCount(3, 'data')
            ->assertJsonPath('data.0.type', 'cash_payment_request')
            ->assertJsonPath('data.0.status', CashPaymentRequestStatusEnum::CONFIRMED->value)
            ->assertJsonPath('data.1.type', 'obligation_consolidation')
            ->assertJsonPath('data.1.status', ObligationConsolidationStatusEnum::ACCEPTED->value)
            ->assertJsonPath('data.2.type', 'borrow_request')
            ->assertJsonPath('data.2.status', BorrowRequestStatusEnum::FUNDED->value);
        $this->assertArrayNotHasKey('acceptance_document', $firstPage->json('data.1'));
        $this->assertArrayNotHasKey('items', $firstPage->json('data.1'));

        $cursor = (string) $firstPage->json('pagination.next_cursor');

        $this->getJson('/api/pairs/'.$pair->id.'/history?limit=3&cursor='.$cursor)
            ->assertOk()
            ->assertJsonPath('pagination.has_more', false)
            ->assertJsonCount(2, 'data')
            ->assertJsonPath('data.0.type', 'debt')
            ->assertJsonPath('data.0.status', DebtStatusEnum::REJECTED->value)
            ->assertJsonPath('data.0.detail_url', '/api/pairs/'.$pair->id.'/debts/'.$debtId)
            ->assertJsonPath('data.1.type', 'expense')
            ->assertJsonPath('data.1.status', ExpenseStatusEnum::SETTLED->value)
            ->assertJsonPath('data.1.detail_url', '/api/pairs/'.$pair->id.'/expenses/'.$expenseId);
    }

    public function test_pair_history_rejects_non_members(): void
    {
        [, , $pair] = $this->makePair();
        Sanctum::actingAs(User::factory()->create());

        $this->getJson('/api/pairs/'.$pair->id.'/history')
            ->assertForbidden()
            ->assertJsonPath('code', 'pair.not_member');
    }

    public function test_pair_history_cursor_preserves_type_and_id_order_for_timestamp_ties(): void
    {
        [$jamshiddin, $jaxongir, $pair] = $this->makePair();
        $timestamp = now()->subDay()->startOfSecond();
        $ids = [
            'expense' => [],
            'debt' => [],
            'borrow_request' => [],
            'obligation_consolidation' => [],
            'cash_payment_request' => [],
        ];

        for ($index = 0; $index < 3; $index++) {
            $ids['expense'][] = $this->expense($pair, $jamshiddin, $timestamp);
            $ids['debt'][] = $this->debt($pair, $jamshiddin, $timestamp);
            $ids['borrow_request'][] = $this->borrowRequest($pair, $jaxongir, $jamshiddin, $timestamp);
            $ids['obligation_consolidation'][] = $this->consolidation(
                $pair,
                $jaxongir,
                $jamshiddin,
                $timestamp,
            );
            $ids['cash_payment_request'][] = $this->cashPaymentRequest(
                $pair,
                $jaxongir,
                $jamshiddin,
                $timestamp,
            );
        }

        $expected = [];
        foreach (array_reverse(array_keys($ids)) as $type) {
            rsort($ids[$type], SORT_NUMERIC);
            foreach ($ids[$type] as $id) {
                $expected[] = $type.':'.$id;
            }
        }

        Sanctum::actingAs($jamshiddin);

        $actual = [];
        $seenCursors = [];
        $cursor = null;
        $pageCount = 0;

        do {
            $url = '/api/pairs/'.$pair->id.'/history?limit=4';
            if ($cursor !== null) {
                $url .= '&cursor='.rawurlencode($cursor);
            }

            $response = $this->getJson($url)
                ->assertOk()
                ->assertJsonPath('pagination.total', 15);

            foreach ($response->json('data') as $item) {
                $actual[] = $item['type'].':'.$item['id'];

                if ($item['type'] === 'borrow_request') {
                    $this->assertSame((int) $jaxongir->id, $item['borrower']['id']);
                    $this->assertSame('Jaxongir Nematov', $item['borrower']['full_name']);
                    $this->assertSame((int) $jamshiddin->id, $item['lender']['id']);
                    $this->assertSame('Jamshiddin Ismailov', $item['lender']['full_name']);
                }
            }

            $pageCount++;
            $hasMore = (bool) $response->json('pagination.has_more');
            $nextCursor = $response->json('pagination.next_cursor');

            if ($hasMore) {
                $this->assertIsString($nextCursor);
                $this->assertNotSame('', $nextCursor);
                $this->assertNotContains($nextCursor, $seenCursors);
                $seenCursors[] = $nextCursor;
                $cursor = $nextCursor;
            } else {
                $this->assertNull($nextCursor);
                $cursor = null;
            }

            $this->assertLessThanOrEqual(4, $pageCount, 'Cursor pagination did not terminate.');
        } while ($hasMore);

        $this->assertSame($expected, $actual);
        $this->assertCount(15, array_unique($actual));
    }

    public function test_pair_history_fetches_only_a_bounded_candidate_page_from_each_source(): void
    {
        [$jamshiddin, $jaxongir, $pair] = $this->makePair();
        $timestamp = now()->subDay()->startOfSecond();

        for ($index = 0; $index < 4; $index++) {
            $this->expense($pair, $jamshiddin, $timestamp);
            $this->debt($pair, $jamshiddin, $timestamp);
            $this->borrowRequest($pair, $jaxongir, $jamshiddin, $timestamp);
            $this->consolidation($pair, $jaxongir, $jamshiddin, $timestamp);
            $this->cashPaymentRequest($pair, $jaxongir, $jamshiddin, $timestamp);
        }

        Sanctum::actingAs($jamshiddin);

        /** @var array<int,QueryExecuted> $queries */
        $queries = [];
        DB::listen(static function (QueryExecuted $query) use (&$queries): void {
            $queries[] = $query;
        });

        $firstPage = $this->getJson('/api/pairs/'.$pair->id.'/history?limit=2')
            ->assertOk()
            ->assertJsonPath('pagination.total', 20)
            ->assertJsonPath('pagination.has_more', true)
            ->assertJsonCount(2, 'data');

        $this->assertBoundedSourceQueries($queries, 3, false);

        $queries = [];
        $cursor = (string) $firstPage->json('pagination.next_cursor');

        $this->getJson('/api/pairs/'.$pair->id.'/history?limit=2&cursor='.rawurlencode($cursor))
            ->assertOk()
            ->assertJsonPath('pagination.total', 20)
            ->assertJsonCount(2, 'data');

        $this->assertBoundedSourceQueries($queries, 3, true);
    }

    /**
     * @return array{0:User,1:User,2:Pair}
     */
    private function makePair(): array
    {
        $jamshiddin = User::factory()->create([
            'first_name' => 'Jamshiddin',
            'last_name' => 'Ismailov',
        ]);
        $jaxongir = User::factory()->create([
            'first_name' => 'Jaxongir',
            'last_name' => 'Nematov',
        ]);

        /** @var Pair $pair */
        $pair = Pair::query()->create([
            'user_min_id' => min($jamshiddin->id, $jaxongir->id),
            'user_max_id' => max($jamshiddin->id, $jaxongir->id),
        ]);

        return [$jamshiddin, $jaxongir, $pair];
    }

    private function expense(Pair $pair, User $creator, \DateTimeInterface $timestamp): int
    {
        $expense = Expense::query()->create([
            'scope_type' => ScopeTypeEnum::PAIR,
            'scope_id' => (int) $pair->id,
            'creator_id' => (int) $creator->id,
            'paid_by_user_id' => (int) $creator->id,
            'title' => 'Settled lunch',
            'due_date' => '2026-06-01',
            'legalization_requested' => true,
            'currency_code' => CurrencyCodeEnum::UZS,
            'status' => ExpenseStatusEnum::SETTLED,
            'split_type' => SplitTypeEnum::EQUAL,
            'planned_amount' => 5000,
            'total_paid' => 5000,
            'finalized_at' => $timestamp,
            'settled_at' => $timestamp,
        ]);
        $expense->forceFill([
            'created_at' => $timestamp,
            'updated_at' => $timestamp,
        ])->save();

        return (int) $expense->id;
    }

    private function debt(Pair $pair, User $creator, \DateTimeInterface $timestamp): int
    {
        $debt = Debt::query()->create([
            'scope_type' => ScopeTypeEnum::PAIR,
            'scope_id' => (int) $pair->id,
            'creator_id' => (int) $creator->id,
            'borrower_id' => (int) $creator->id,
            'mode' => DebtModeEnum::COLLECT_ONLY,
            'currency_code' => CurrencyCodeEnum::UZS,
            'title' => 'Rejected loan',
            'due_date' => '2026-06-02',
            'legalization_requested' => true,
            'split_type' => SplitTypeEnum::CUSTOM,
            'status' => DebtStatusEnum::REJECTED,
            'finalized_amount' => '30.00',
            'finalized_at' => $timestamp,
        ]);
        $debt->forceFill([
            'created_at' => $timestamp,
            'updated_at' => $timestamp,
        ])->save();

        return (int) $debt->id;
    }

    private function borrowRequest(Pair $pair, User $borrower, User $lender, \DateTimeInterface $timestamp): int
    {
        $borrowRequest = BorrowRequest::query()->create([
            'pair_id' => (int) $pair->id,
            'creator_id' => (int) $borrower->id,
            'borrower_id' => (int) $borrower->id,
            'lender_id' => (int) $lender->id,
            'title' => 'Funded taxi',
            'amount' => '25.00',
            'currency_code' => CurrencyCodeEnum::UZS,
            'status' => BorrowRequestStatusEnum::FUNDED,
            'accepted_at' => $timestamp,
            'funded_at' => $timestamp,
        ]);
        $borrowRequest->forceFill([
            'created_at' => $timestamp,
            'updated_at' => $timestamp,
        ])->save();

        return (int) $borrowRequest->id;
    }

    private function consolidation(Pair $pair, User $requester, User $reviewer, \DateTimeInterface $timestamp): int
    {
        $proposal = ObligationConsolidationProposal::query()->create([
            'pair_id' => (int) $pair->id,
            'requester_id' => (int) $requester->id,
            'reviewer_id' => (int) $reviewer->id,
            'debtor_id' => (int) $requester->id,
            'creditor_id' => (int) $reviewer->id,
            'accepted_by_user_id' => (int) $reviewer->id,
            'status' => ObligationConsolidationStatusEnum::ACCEPTED,
            'title' => 'Accepted settlement',
            'due_date' => '2026-06-30',
            'target_currency_code' => CurrencyCodeEnum::UZS,
            'target_amount' => 8000,
            'source_totals' => [['currency_code' => 'UZS', 'amount' => '80.00']],
            'document_payload' => ['content_hash' => str_repeat('a', 64)],
            'document_hash' => str_repeat('a', 64),
            'acceptance_text' => 'Accepted consolidation terms.',
            'accepted_at' => $timestamp,
        ]);
        $proposal->forceFill([
            'created_at' => $timestamp,
            'updated_at' => $timestamp,
        ])->save();

        return (int) $proposal->id;
    }

    private function cashPaymentRequest(Pair $pair, User $payer, User $receiver, \DateTimeInterface $timestamp): int
    {
        $request = CashPaymentRequest::query()->create([
            'scope_type' => ScopeTypeEnum::PAIR,
            'scope_id' => (int) $pair->id,
            'payer_id' => (int) $payer->id,
            'receiver_id' => (int) $receiver->id,
            'amount' => 8000,
            'currency_code' => CurrencyCodeEnum::UZS,
            'status' => CashPaymentRequestStatusEnum::CONFIRMED,
            'requested_at' => $timestamp,
            'confirmed_at' => $timestamp,
        ]);
        $request->forceFill([
            'created_at' => $timestamp,
            'updated_at' => $timestamp,
        ])->save();

        return (int) $request->id;
    }

    /**
     * @param  array<int,QueryExecuted>  $queries
     */
    private function assertBoundedSourceQueries(array $queries, int $candidateLimit, bool $hasCursor): void
    {
        $sourceQueries = array_values(array_filter(
            $queries,
            static fn (QueryExecuted $query): bool => preg_match(
                '/select \* from [`"](?:expenses|debts|borrow_requests|obligation_consolidation_proposals|cash_payment_requests)[`"]/',
                $query->sql,
            ) === 1,
        ));

        $this->assertCount(5, $sourceQueries, 'Expected one bounded item query per history source.');

        foreach ($sourceQueries as $query) {
            $this->assertMatchesRegularExpression('/order by COALESCE\(/i', $query->sql);
            $this->assertMatchesRegularExpression('/\blimit '.$candidateLimit.'\b/i', $query->sql);

            if ($hasCursor) {
                $this->assertMatchesRegularExpression('/COALESCE\(.+?\) < \?/i', $query->sql);
                $this->assertMatchesRegularExpression('/COALESCE\(.+?\) = \?/i', $query->sql);
            }
        }
    }
}
