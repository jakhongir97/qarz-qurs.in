<?php

declare(strict_types=1);

namespace Tests\Feature\ObligationConsolidations;

use App\Domain\Debts\Enums\DebtModeEnum;
use App\Domain\Debts\Enums\DebtStatusEnum;
use App\Domain\Debts\Models\Debt;
use App\Domain\Expenses\Enums\ExpenseStatusEnum;
use App\Domain\Expenses\Models\Expense;
use App\Domain\ObligationConsolidations\Enums\ObligationConsolidationStatusEnum;
use App\Domain\ObligationConsolidations\Models\ObligationConsolidationProposal;
use App\Domain\Obligations\Enums\ObligationSourceTypeEnum;
use App\Domain\Obligations\Enums\ObligationStatusEnum;
use App\Domain\Obligations\Models\Obligation;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Payments\Enums\CashPaymentRequestStatusEnum;
use App\Domain\Payments\Models\CashPaymentRequest;
use App\Domain\Payments\Models\CashPaymentRequestAllocation;
use App\Domain\Shared\Enums\CurrencyCodeEnum;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Enums\SplitTypeEnum;
use App\Domain\Users\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Artisan;
use Illuminate\Support\Facades\Schedule;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

final class PairObligationConsolidationTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();

        config()->set('obligations.consolidation.enabled', true);
        config()->set('obligations.netting.pair_same_currency_enabled', false);
        config()->set('currency.fx.provider', 'static');
        config()->set('currency.rates.usd_to_uzs', '12000');
        config()->set('currency.rates.fallback_to_uzs.USD', '12000');
    }

    public function test_pair_consolidation_is_feature_gated(): void
    {
        config()->set('obligations.consolidation.enabled', false);

        [$debtor, $creditor, $pair] = $this->pairUsers();
        $this->createExpenseObligation($pair, $debtor, $creditor, 50000, CurrencyCodeEnum::UZS, 'April lunch', 'April 2026');

        Sanctum::actingAs($debtor);

        $this->postJson('/api/pairs/' . $pair->id . '/obligation-consolidations/preview', [
            'target_currency_code' => CurrencyCodeEnum::UZS->value,
        ])->assertNotFound()
            ->assertJsonPath('code', 'obligation_consolidation.disabled');
    }

    public function test_creditor_can_reject_pair_consolidation_without_changing_obligations(): void
    {
        [$debtor, $creditor, $pair] = $this->pairUsers();
        $first = $this->createExpenseObligation($pair, $debtor, $creditor, 50000, CurrencyCodeEnum::UZS, 'April lunch', 'April 2026');
        $second = $this->createDebtObligation($pair, $debtor, $creditor, 70000, CurrencyCodeEnum::UZS, 'May loan', 'May 2026');

        Sanctum::actingAs($debtor);

        $proposalId = (int) $this->postJson('/api/pairs/' . $pair->id . '/obligation-consolidations', [
            'target_currency_code' => CurrencyCodeEnum::UZS->value,
        ])->assertCreated()
            ->assertJsonPath('data.status', ObligationConsolidationStatusEnum::PENDING->value)
            ->assertJsonPath('data.period', 'April 2026 - May 2026')
            ->assertJsonPath('data.target_amount', '1200.00')
            ->json('data.id');

        Sanctum::actingAs($creditor);

        $this->postJson('/api/pairs/' . $pair->id . '/obligation-consolidations/' . $proposalId . '/decision', [
            'decision' => 'reject',
            'rejection_reason' => 'Keep them separate',
        ])->assertOk()
            ->assertJsonPath('data.status', ObligationConsolidationStatusEnum::REJECTED->value)
            ->assertJsonPath('data.rejection_reason', 'Keep them separate');

        $this->assertSame(ObligationStatusEnum::OPEN, $first->refresh()->status);
        $this->assertSame(ObligationStatusEnum::OPEN, $second->refresh()->status);
        $this->assertSame(0, Obligation::query()
            ->where('source_type', ObligationSourceTypeEnum::CONSOLIDATION->value)
            ->count());
        $this->assertDatabaseHas('obligation_consolidation_items', [
            'proposal_id' => $proposalId,
            'active_obligation_id' => null,
        ]);
    }

    public function test_expired_proposal_releases_its_obligation_for_a_new_proposal(): void
    {
        config()->set('obligations.consolidation.pending_timeout_hours', 1);
        [$debtor, $creditor, $pair] = $this->pairUsers();
        $obligation = $this->createExpenseObligation(
            $pair,
            $debtor,
            $creditor,
            50000,
            CurrencyCodeEnum::UZS,
            'April lunch',
            'April 2026'
        );

        Sanctum::actingAs($debtor);
        $created = $this->postJson('/api/pairs/'.$pair->id.'/obligation-consolidations', [
            'target_currency_code' => CurrencyCodeEnum::UZS->value,
            'obligation_ids' => [$obligation->id],
        ])->assertCreated()
            ->assertJsonPath('data.expires_at', static fn (mixed $value): bool => is_string($value));
        $firstProposalId = (int) $created->json('data.id');

        $this->assertDatabaseHas('obligation_consolidation_items', [
            'proposal_id' => $firstProposalId,
            'active_obligation_id' => $obligation->id,
        ]);

        $this->travel(2)->hours();

        $this->getJson('/api/pairs/'.$pair->id.'/obligation-consolidations')
            ->assertOk()
            ->assertJsonPath('data.0.id', $firstProposalId)
            ->assertJsonPath('data.0.status', ObligationConsolidationStatusEnum::EXPIRED->value)
            ->assertJsonPath('data.0.expires_at', static fn (mixed $value): bool => is_string($value));

        $this->assertSame(0, Artisan::call('obligation-consolidations:expire-stale'));
        $this->assertStringContainsString(
            'Expired stale obligation consolidation proposals: 0',
            Artisan::output()
        );

        $this->assertDatabaseHas('obligation_consolidation_proposals', [
            'id' => $firstProposalId,
            'status' => ObligationConsolidationStatusEnum::EXPIRED->value,
        ]);
        $this->assertDatabaseHas('obligation_consolidation_items', [
            'proposal_id' => $firstProposalId,
            'active_obligation_id' => null,
        ]);

        $this->postJson('/api/pairs/'.$pair->id.'/obligation-consolidations', [
            'target_currency_code' => CurrencyCodeEnum::UZS->value,
            'obligation_ids' => [$obligation->id],
        ])->assertCreated();
    }

    public function test_stale_consolidation_cleanup_is_scheduled(): void
    {
        $event = collect(Schedule::events())->first(
            static fn ($event): bool => str_contains(
                (string) $event->command,
                'obligation-consolidations:expire-stale'
            )
        );

        $this->assertNotNull($event);
        $this->assertSame('*/15 * * * *', $event->expression);
    }

    public function test_pair_consolidation_ignores_obligations_waiting_for_cash_confirmation(): void
    {
        [$debtor, $creditor, $pair] = $this->pairUsers();
        $obligation = $this->createExpenseObligation($pair, $debtor, $creditor, 50000, CurrencyCodeEnum::UZS, 'April lunch', 'April 2026');

        $cashRequest = CashPaymentRequest::query()->create([
            'scope_type' => ScopeTypeEnum::PAIR,
            'scope_id' => (int) $pair->id,
            'payer_id' => (int) $debtor->id,
            'receiver_id' => (int) $creditor->id,
            'amount' => 50000,
            'currency_code' => CurrencyCodeEnum::UZS,
            'status' => CashPaymentRequestStatusEnum::PENDING,
            'requested_at' => now(),
        ]);
        CashPaymentRequestAllocation::query()->create([
            'cash_payment_request_id' => (int) $cashRequest->id,
            'obligation_id' => (int) $obligation->id,
            'amount' => 50000,
        ]);

        Sanctum::actingAs($debtor);

        $this->postJson('/api/pairs/' . $pair->id . '/obligation-consolidations/preview', [
            'target_currency_code' => CurrencyCodeEnum::UZS->value,
        ])->assertUnprocessable()
            ->assertJsonPath('code', 'obligation_consolidation.no_open_obligations');

        $this->postJson('/api/pairs/' . $pair->id . '/obligation-consolidations/preview', [
            'target_currency_code' => CurrencyCodeEnum::UZS->value,
            'obligation_ids' => [$obligation->id],
        ])->assertUnprocessable()
            ->assertJsonPath('code', 'obligation_consolidation.obligations_invalid');
    }

    public function test_expired_cash_reservation_does_not_block_consolidation(): void
    {
        [$debtor, $creditor, $pair] = $this->pairUsers();
        $obligation = $this->createExpenseObligation(
            $pair,
            $debtor,
            $creditor,
            50000,
            CurrencyCodeEnum::UZS,
            'April lunch',
            'April 2026'
        );

        $cashRequest = CashPaymentRequest::query()->create([
            'scope_type' => ScopeTypeEnum::PAIR,
            'scope_id' => (int) $pair->id,
            'payer_id' => (int) $debtor->id,
            'receiver_id' => (int) $creditor->id,
            'amount' => 50000,
            'currency_code' => CurrencyCodeEnum::UZS,
            'status' => CashPaymentRequestStatusEnum::PENDING,
            'requested_at' => now()->subHours(2),
            'expires_at' => now()->subMinute(),
        ]);
        CashPaymentRequestAllocation::query()->create([
            'cash_payment_request_id' => (int) $cashRequest->id,
            'obligation_id' => (int) $obligation->id,
            'amount' => 50000,
        ]);

        Sanctum::actingAs($debtor);
        $this->postJson('/api/pairs/'.$pair->id.'/obligation-consolidations/preview', [
            'target_currency_code' => CurrencyCodeEnum::UZS->value,
            'obligation_ids' => [$obligation->id],
        ])->assertOk()
            ->assertJsonPath('data.items.0.obligation_id', $obligation->id);

        $proposal = $this->postJson('/api/pairs/'.$pair->id.'/obligation-consolidations', [
            'target_currency_code' => CurrencyCodeEnum::UZS->value,
            'obligation_ids' => [$obligation->id],
        ])->assertCreated()->json('data');

        Sanctum::actingAs($creditor);
        $this->postJson('/api/pairs/'.$pair->id.'/obligation-consolidations/'.$proposal['id'].'/decision', [
            'decision' => 'accept',
            'accepted_consolidation_terms' => true,
            'accepted_consolidation_document_hash' => $proposal['document_hash'],
        ])->assertOk()
            ->assertJsonPath('data.status', ObligationConsolidationStatusEnum::ACCEPTED->value);
    }

    public function test_creditor_can_accept_mixed_currency_pair_consolidation(): void
    {
        [$debtor, $creditor, $pair] = $this->pairUsers();
        $uzs = $this->createExpenseObligation($pair, $debtor, $creditor, 500000, CurrencyCodeEnum::UZS, 'April rent', 'April 2026');
        $usd = $this->createDebtObligation($pair, $debtor, $creditor, 10000, CurrencyCodeEnum::USD, 'May loan', 'May 2026');

        Sanctum::actingAs($debtor);

        $preview = $this->postJson('/api/pairs/' . $pair->id . '/obligation-consolidations/preview', [
            'target_currency_code' => CurrencyCodeEnum::UZS->value,
            'obligation_ids' => [$uzs->id, $usd->id],
            'due_date' => '2026-06-30',
        ])->assertOk()
            ->assertJsonPath('data.period', 'April 2026 - May 2026')
            ->assertJsonPath('data.due_date', '2026-06-30')
            ->assertJsonPath('data.target_currency_code', CurrencyCodeEnum::UZS->value)
            ->assertJsonPath('data.target_amount', '1205000.00')
            ->assertJsonPath('data.items.1.fx_rate', '12000.000000000000')
            ->json('data');

        $proposal = $this->postJson('/api/pairs/' . $pair->id . '/obligation-consolidations', [
            'target_currency_code' => CurrencyCodeEnum::UZS->value,
            'obligation_ids' => [$uzs->id, $usd->id],
            'due_date' => '2026-06-30',
        ])->assertCreated()
            ->assertJsonPath('data.document_hash', $preview['acceptance_document']['content_hash'])
            ->json('data');

        Sanctum::actingAs($creditor);

        $accepted = $this->postJson('/api/pairs/' . $pair->id . '/obligation-consolidations/' . $proposal['id'] . '/decision', [
            'decision' => 'accept',
            'accepted_consolidation_terms' => true,
            'accepted_consolidation_document_hash' => $proposal['document_hash'],
        ])->assertOk()
            ->assertJsonPath('data.status', ObligationConsolidationStatusEnum::ACCEPTED->value)
            ->json('data');

        $newObligationId = (int) $accepted['applied_obligation_id'];
        $newObligation = Obligation::query()->findOrFail($newObligationId);

        $this->assertSame(ObligationStatusEnum::CLOSED, $uzs->refresh()->status);
        $this->assertSame(ObligationStatusEnum::CLOSED, $usd->refresh()->status);
        $this->assertSame(ObligationStatusEnum::OPEN, $newObligation->status);
        $this->assertSame(ObligationSourceTypeEnum::CONSOLIDATION, $newObligation->source_type);
        $this->assertSame((int) $proposal['id'], (int) $newObligation->source_id);
        $this->assertSame($debtor->id, (int) $newObligation->debtor_id);
        $this->assertSame($creditor->id, (int) $newObligation->creditor_id);
        $this->assertSame(CurrencyCodeEnum::UZS, $newObligation->currency_code);
        $this->assertSame(120500000, (int) $newObligation->amount);

        $this->assertDatabaseHas('obligation_consolidation_proposals', [
            'id' => $proposal['id'],
            'status' => ObligationConsolidationStatusEnum::ACCEPTED->value,
            'applied_obligation_id' => $newObligationId,
        ]);
        $this->assertDatabaseCount('obligation_consolidation_items', 2);

        Sanctum::actingAs($debtor);

        $this->getJson('/api/me/balances?type=pay&scope_type=' . ScopeTypeEnum::PAIR->value . '&scope_id=' . $pair->id)
            ->assertOk()
            ->assertJsonPath('data.items_count', 1)
            ->assertJsonPath('data.items.0.obligation_id', $newObligationId)
            ->assertJsonPath('data.items.0.title', 'Consolidated obligation')
            ->assertJsonPath('data.items.0.amount', '1205000.00');
    }

    /**
     * @return array{0:User,1:User,2:Pair}
     */
    private function pairUsers(): array
    {
        $debtor = User::factory()->create();
        $creditor = User::factory()->create();

        /** @var Pair $pair */
        $pair = Pair::query()->create([
            'user_min_id' => min($debtor->id, $creditor->id),
            'user_max_id' => max($debtor->id, $creditor->id),
        ]);

        return [$debtor, $creditor, $pair];
    }

    private function createExpenseObligation(
        Pair $pair,
        User $debtor,
        User $creditor,
        int $amountMinor,
        CurrencyCodeEnum $currency,
        string $title,
        string $period,
    ): Obligation {
        /** @var Expense $expense */
        $expense = Expense::query()->create([
            'scope_type' => ScopeTypeEnum::PAIR,
            'scope_id' => (int) $pair->id,
            'creator_id' => (int) $creditor->id,
            'paid_by_user_id' => (int) $creditor->id,
            'title' => $title,
            'period' => $period,
            'due_date' => '2026-06-01',
            'currency_code' => $currency,
            'status' => ExpenseStatusEnum::ACTIVE,
            'split_type' => SplitTypeEnum::EQUAL,
            'planned_amount' => $amountMinor,
            'total_paid' => $amountMinor,
            'finalized_at' => now(),
        ]);

        return $this->createObligation(
            pair: $pair,
            debtor: $debtor,
            creditor: $creditor,
            sourceType: ObligationSourceTypeEnum::EXPENSE,
            sourceId: (int) $expense->id,
            amountMinor: $amountMinor,
            currency: $currency,
        );
    }

    private function createDebtObligation(
        Pair $pair,
        User $debtor,
        User $creditor,
        int $amountMinor,
        CurrencyCodeEnum $currency,
        string $title,
        string $period,
    ): Obligation {
        /** @var Debt $debt */
        $debt = Debt::query()->create([
            'scope_type' => ScopeTypeEnum::PAIR,
            'scope_id' => (int) $pair->id,
            'creator_id' => (int) $creditor->id,
            'borrower_id' => (int) $debtor->id,
            'mode' => DebtModeEnum::COLLECT_ONLY,
            'currency_code' => $currency,
            'title' => $title,
            'period' => $period,
            'due_date' => '2026-06-01',
            'split_type' => SplitTypeEnum::EQUAL,
            'status' => DebtStatusEnum::ACTIVE,
            'finalized_amount' => number_format($amountMinor / 100, 2, '.', ''),
            'finalized_at' => now(),
        ]);

        return $this->createObligation(
            pair: $pair,
            debtor: $debtor,
            creditor: $creditor,
            sourceType: ObligationSourceTypeEnum::DEBT,
            sourceId: (int) $debt->id,
            amountMinor: $amountMinor,
            currency: $currency,
        );
    }

    private function createObligation(
        Pair $pair,
        User $debtor,
        User $creditor,
        ObligationSourceTypeEnum $sourceType,
        int $sourceId,
        int $amountMinor,
        CurrencyCodeEnum $currency,
    ): Obligation {
        /** @var Obligation $obligation */
        $obligation = Obligation::query()->create([
            'scope_type' => ScopeTypeEnum::PAIR,
            'scope_id' => (int) $pair->id,
            'source_type' => $sourceType,
            'source_id' => $sourceId,
            'creditor_id' => (int) $creditor->id,
            'debtor_id' => (int) $debtor->id,
            'amount' => $amountMinor,
            'currency_code' => $currency,
            'status' => ObligationStatusEnum::OPEN,
        ]);

        return $obligation;
    }
}
