<?php

declare(strict_types=1);

namespace Tests\Feature\Payments;

use App\Domain\Obligations\Enums\ObligationSourceTypeEnum;
use App\Domain\Obligations\Enums\ObligationStatusEnum;
use App\Domain\Obligations\Models\Obligation;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Payments\Models\CashPaymentRequest;
use App\Domain\Payments\Models\PaymentIdempotency;
use App\Domain\Shared\Enums\CurrencyCodeEnum;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Users\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

final class PayReviewIntegrityTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();

        config()->set('payments.review_ttl_seconds', 60);
        config()->set('obligations.netting.pair_same_currency_enabled', false);
    }

    public function test_execute_requires_the_exact_server_reviewed_input(): void
    {
        [$debtor, $pair] = $this->pairWithObligation(300);
        Sanctum::actingAs($debtor);

        $previewPayload = $this->previewPayload($pair, '3.00');
        $preview = $this->postJson('/api/pay/preview', $previewPayload)
            ->assertOk()
            ->assertJsonStructure(['data' => ['review_token', 'review_expires_at']]);
        $reviewToken = (string) $preview->json('data.review_token');

        $this->postJson('/api/pay', $this->executePayload($pair, '3.00'))
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['review_token']);

        $this->postJson('/api/pay', $this->executePayload($pair, '2.00') + [
            'review_token' => $reviewToken,
        ])->assertConflict()
            ->assertJsonPath('code', 'payment.review_mismatch');

        $this->assertSame(0, CashPaymentRequest::query()->count());
        $this->assertSame(0, PaymentIdempotency::query()->count());
    }

    public function test_execute_rejects_a_review_after_ledger_state_changes(): void
    {
        [$debtor, $pair, $obligation] = $this->pairWithObligation(300);
        Sanctum::actingAs($debtor);

        $reviewToken = (string) $this->postJson('/api/pay/preview', $this->previewPayload($pair, '3.00'))
            ->assertOk()
            ->json('data.review_token');

        $obligation->update(['amount' => 400]);

        $this->postJson('/api/pay', $this->executePayload($pair, '3.00') + [
            'review_token' => $reviewToken,
        ])->assertConflict()
            ->assertJsonPath('code', 'payment.review_stale');

        $this->assertSame(0, CashPaymentRequest::query()->count());
        $this->assertSame(0, PaymentIdempotency::query()->count());
    }

    public function test_execute_rejects_expired_and_tampered_reviews(): void
    {
        config()->set('payments.review_ttl_seconds', 1);
        [$debtor, $pair] = $this->pairWithObligation(300);
        Sanctum::actingAs($debtor);

        $reviewToken = (string) $this->postJson('/api/pay/preview', $this->previewPayload($pair, '3.00'))
            ->assertOk()
            ->json('data.review_token');

        $this->postJson('/api/pay', $this->executePayload($pair, '3.00') + [
            'review_token' => $reviewToken.'tampered',
        ])->assertConflict()
            ->assertJsonPath('code', 'payment.review_invalid');

        $this->travel(2)->seconds();
        $this->postJson('/api/pay', $this->executePayload($pair, '3.00', '22222222-2222-4222-8222-222222222222') + [
            'review_token' => $reviewToken,
        ])->assertConflict()
            ->assertJsonPath('code', 'payment.review_expired');
        $this->travelBack();

        $this->assertSame(0, CashPaymentRequest::query()->count());
        $this->assertSame(0, PaymentIdempotency::query()->count());
    }

    public function test_completed_idempotent_retry_does_not_depend_on_review_expiry(): void
    {
        config()->set('payments.review_ttl_seconds', 1);
        [$debtor, $pair] = $this->pairWithObligation(300);
        Sanctum::actingAs($debtor);

        $reviewToken = (string) $this->postJson('/api/pay/preview', $this->previewPayload($pair, '3.00'))
            ->assertOk()
            ->json('data.review_token');
        $payload = $this->executePayload($pair, '3.00') + ['review_token' => $reviewToken];

        $first = $this->postJson('/api/pay', $payload)->assertOk();
        $requestId = (int) $first->json('data.cash_payment_requests.0.id');

        $this->travel(2)->seconds();
        $this->postJson('/api/pay', $payload)
            ->assertOk()
            ->assertJsonPath('data.idempotent_replay', true)
            ->assertJsonPath('data.cash_payment_requests.0.id', $requestId);
        $this->travelBack();

        $this->assertSame(1, CashPaymentRequest::query()->count());
        $this->assertSame(1, PaymentIdempotency::query()->count());
    }

    public function test_cash_request_persists_the_reviewed_cross_currency_tender_snapshot(): void
    {
        config()->set('currency.fx.provider', 'static');
        config()->set('currency.rates.usd_to_uzs', '12000');
        config()->set('currency.rates.fallback_to_uzs.USD', '12000');
        [$debtor, $pair] = $this->pairWithObligation(900, CurrencyCodeEnum::USD);
        Sanctum::actingAs($debtor);

        $currencyInput = [
            'pay_currency_code' => 'UZS',
            'source_currency_code' => 'USD',
        ];
        $previewPayload = $this->previewPayload($pair, '108000.00') + $currencyInput;
        $reviewToken = (string) $this->postJson('/api/pay/preview', $previewPayload)
            ->assertOk()
            ->assertJsonPath('data.total_allocated', '9.00')
            ->assertJsonPath('data.total_allocated_pay_amount', '108000.00')
            ->json('data.review_token');

        $response = $this->postJson(
            '/api/pay',
            $this->executePayload($pair, '108000.00') + $currencyInput + ['review_token' => $reviewToken],
        )->assertOk()
            ->assertJsonPath('data.cash_payment_requests.0.amount', '9.00')
            ->assertJsonPath('data.cash_payment_requests.0.currency_code', 'USD')
            ->assertJsonPath('data.cash_payment_requests.0.tender_amount', '108000.00')
            ->assertJsonPath('data.cash_payment_requests.0.tender_currency_code', 'UZS')
            ->assertJsonPath('data.cash_payment_requests.0.reviewed_fx_rate', '12000.000000000000');

        $requestId = (int) $response->json('data.cash_payment_requests.0.id');
        $this->assertDatabaseHas('cash_payment_requests', [
            'id' => $requestId,
            'amount' => 900,
            'currency_code' => 'USD',
            'tender_amount' => 10_800_000,
            'tender_currency_code' => 'UZS',
            'reviewed_fx_rate' => '12000.000000000000',
        ]);
    }

    public function test_preview_resolves_every_supported_source_title_in_one_batch_query(): void
    {
        $debtor = User::factory()->create();
        $creditor = User::factory()->create();
        $pair = Pair::query()->create([
            'user_min_id' => min($debtor->id, $creditor->id),
            'user_max_id' => max($debtor->id, $creditor->id),
        ]);
        $now = now();
        $groupId = DB::table('groups')->insertGetId([
            'owner_id' => $creditor->id,
            'title' => 'Title fixture group',
            'status' => 1,
            'created_at' => $now,
            'updated_at' => $now,
        ]);

        $sourceTitles = [
            ObligationSourceTypeEnum::DEBT->value => 'Laptop loan',
            ObligationSourceTypeEnum::EXPENSE->value => 'Team dinner',
            ObligationSourceTypeEnum::EXPENSE_BUNDLE->value => 'Summer trip',
            ObligationSourceTypeEnum::BORROW_REQUEST->value => 'Emergency loan',
            ObligationSourceTypeEnum::CONSOLIDATION->value => 'Combined balance',
        ];
        $sourceIds = [
            ObligationSourceTypeEnum::DEBT->value => DB::table('debts')->insertGetId([
                'scope_type' => ScopeTypeEnum::PAIR->value,
                'scope_id' => $pair->id,
                'creator_id' => $creditor->id,
                'borrower_id' => $debtor->id,
                'mode' => 1,
                'currency_code' => CurrencyCodeEnum::UZS->value,
                'title' => $sourceTitles[ObligationSourceTypeEnum::DEBT->value],
                'split_type' => 1,
                'status' => 1,
                'created_at' => $now,
                'updated_at' => $now,
            ]),
            ObligationSourceTypeEnum::EXPENSE->value => DB::table('expenses')->insertGetId([
                'scope_type' => ScopeTypeEnum::PAIR->value,
                'scope_id' => $pair->id,
                'creator_id' => $creditor->id,
                'paid_by_user_id' => $creditor->id,
                'title' => $sourceTitles[ObligationSourceTypeEnum::EXPENSE->value],
                'currency_code' => CurrencyCodeEnum::UZS->value,
                'status' => 1,
                'split_type' => 1,
                'created_at' => $now,
                'updated_at' => $now,
            ]),
            ObligationSourceTypeEnum::EXPENSE_BUNDLE->value => DB::table('expense_bundles')->insertGetId([
                'group_id' => $groupId,
                'creator_id' => $creditor->id,
                'title' => $sourceTitles[ObligationSourceTypeEnum::EXPENSE_BUNDLE->value],
                'status' => 1,
                'created_at' => $now,
                'updated_at' => $now,
            ]),
            ObligationSourceTypeEnum::BORROW_REQUEST->value => DB::table('borrow_requests')->insertGetId([
                'pair_id' => $pair->id,
                'creator_id' => $debtor->id,
                'borrower_id' => $debtor->id,
                'lender_id' => $creditor->id,
                'title' => $sourceTitles[ObligationSourceTypeEnum::BORROW_REQUEST->value],
                'amount' => '1.00',
                'currency_code' => CurrencyCodeEnum::UZS->value,
                'status' => 1,
                'created_at' => $now,
                'updated_at' => $now,
            ]),
            ObligationSourceTypeEnum::CONSOLIDATION->value => DB::table('obligation_consolidation_proposals')->insertGetId([
                'pair_id' => $pair->id,
                'requester_id' => $debtor->id,
                'reviewer_id' => $creditor->id,
                'debtor_id' => $debtor->id,
                'creditor_id' => $creditor->id,
                'status' => 1,
                'title' => $sourceTitles[ObligationSourceTypeEnum::CONSOLIDATION->value],
                'target_currency_code' => CurrencyCodeEnum::UZS->value,
                'target_amount' => 100,
                'source_totals' => json_encode([], JSON_THROW_ON_ERROR),
                'document_payload' => json_encode([], JSON_THROW_ON_ERROR),
                'document_hash' => str_repeat('a', 64),
                'acceptance_text' => 'Fixture acceptance text',
                'created_at' => $now,
                'updated_at' => $now,
            ]),
        ];

        foreach ($sourceIds as $sourceType => $sourceId) {
            Obligation::query()->create([
                'scope_type' => ScopeTypeEnum::PAIR,
                'scope_id' => $pair->id,
                'source_type' => $sourceType,
                'source_id' => $sourceId,
                'creditor_id' => $creditor->id,
                'debtor_id' => $debtor->id,
                'amount' => 100,
                'currency_code' => CurrencyCodeEnum::UZS,
                'status' => ObligationStatusEnum::OPEN,
            ]);
        }

        $missingSourceId = 9_999_999;
        Obligation::query()->create([
            'scope_type' => ScopeTypeEnum::PAIR,
            'scope_id' => $pair->id,
            'source_type' => ObligationSourceTypeEnum::EXPENSE,
            'source_id' => $missingSourceId,
            'creditor_id' => $creditor->id,
            'debtor_id' => $debtor->id,
            'amount' => 100,
            'currency_code' => CurrencyCodeEnum::UZS,
            'status' => ObligationStatusEnum::OPEN,
        ]);

        $titleLookupQueries = 0;
        DB::listen(static function ($query) use (&$titleLookupQueries): void {
            if (str_contains($query->sql, 'source_obligation')
                && str_contains($query->sql, 'source_title')) {
                $titleLookupQueries++;
            }
        });

        Sanctum::actingAs($debtor);
        $response = $this->postJson('/api/pay/preview', $this->previewPayload($pair, '6.00'))
            ->assertOk()
            ->assertJsonCount(6, 'data.allocations');

        $allocations = collect($response->json('data.allocations'));
        foreach ($sourceTitles as $sourceType => $expectedTitle) {
            $this->assertSame(
                $expectedTitle,
                $allocations->firstWhere('source_type', $sourceType)['source_title'] ?? null,
            );
        }
        $this->assertNull(
            $allocations->firstWhere('source_id', $missingSourceId)['source_title'] ?? null,
        );
        $this->assertSame(1, $titleLookupQueries);
    }

    /**
     * @return array{0:User,1:Pair,2:Obligation}
     */
    private function pairWithObligation(
        int $amountMinor,
        CurrencyCodeEnum $currencyCode = CurrencyCodeEnum::UZS,
    ): array
    {
        $debtor = User::factory()->create();
        $creditor = User::factory()->create();
        $pair = Pair::query()->create([
            'user_min_id' => min($debtor->id, $creditor->id),
            'user_max_id' => max($debtor->id, $creditor->id),
        ]);
        $obligation = Obligation::query()->create([
            'scope_type' => ScopeTypeEnum::PAIR,
            'scope_id' => (int) $pair->id,
            'source_type' => ObligationSourceTypeEnum::EXPENSE,
            'source_id' => 91,
            'creditor_id' => (int) $creditor->id,
            'debtor_id' => (int) $debtor->id,
            'amount' => $amountMinor,
            'currency_code' => $currencyCode,
            'status' => ObligationStatusEnum::OPEN,
        ]);

        return [$debtor, $pair, $obligation];
    }

    /**
     * @return array<string, mixed>
     */
    private function previewPayload(Pair $pair, string $amount): array
    {
        return [
            'scope_type' => 'pair',
            'scope_id' => (int) $pair->id,
            'amount' => $amount,
            'mode' => 'all',
        ];
    }

    /**
     * @return array<string, mixed>
     */
    private function executePayload(
        Pair $pair,
        string $amount,
        string $idempotencyKey = '11111111-1111-4111-8111-111111111111',
    ): array {
        return $this->previewPayload($pair, $amount) + [
            'payment_method' => 'cash',
            'idempotency_key' => $idempotencyKey,
        ];
    }
}
