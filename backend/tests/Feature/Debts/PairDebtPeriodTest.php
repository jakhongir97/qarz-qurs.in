<?php

declare(strict_types=1);

namespace Tests\Feature\Debts;

use App\Domain\Admin\Actions\FeatureFlagResolver;
use App\Domain\Debts\Enums\DebtModeEnum;
use App\Domain\Debts\Enums\DebtStatusEnum;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Users\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

final class PairDebtPeriodTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();

        config()->set('obligations.netting.pair_same_currency_enabled', false);
        config()->set('obligations.legalization.pair_required', false);
        app(FeatureFlagResolver::class)->forget('obligations.legalization.pair_required');
    }

    public function test_pair_debt_period_is_optional_and_returned_in_responses(): void
    {
        [$creator, $pair] = $this->makePair();

        Sanctum::actingAs($creator);

        $createResponse = $this->postJson('/api/pairs/'.$pair->id.'/debts', [
            'title' => 'Short loan',
            'amount' => '50.00',
            'mode' => DebtModeEnum::REPAY_EXACT->value,
            'period' => '3 months',
            'due_date' => '2026-06-30',
        ]);

        $createResponse->assertCreated()
            ->assertJsonPath('data.period', '3 months')
            ->assertJsonPath('data.legalization_requested', false);

        $debtId = (int) $createResponse->json('data.id');

        $this->assertDatabaseHas('debts', [
            'id' => $debtId,
            'creator_id' => $creator->id,
            'borrower_id' => $creator->id,
            'period' => '3 months',
            'due_date' => '2026-06-30',
            'legalization_requested' => false,
        ]);

        $this->getJson('/api/pairs/'.$pair->id.'/debts')
            ->assertOk()
            ->assertJsonPath('data.0.period', '3 months')
            ->assertJsonPath('data.0.legalization_requested', false);

        $this->getJson('/api/pairs/'.$pair->id.'/debts/'.$debtId)
            ->assertOk()
            ->assertJsonPath('data.period', '3 months')
            ->assertJsonPath('data.legalization_requested', false);

        $this->postJson('/api/pairs/'.$pair->id.'/debts/'.$debtId.'/finalize')
            ->assertOk()
            ->assertJsonPath('data.period', '3 months')
            ->assertJsonPath('data.legalization_requested', false);

        $this->postJson('/api/pairs/'.$pair->id.'/debts', [
            'title' => 'No period loan',
            'amount' => '25.00',
            'mode' => DebtModeEnum::COLLECT_ONLY->value,
            'due_date' => '2026-07-15',
        ])->assertCreated()
            ->assertJsonPath('data.period', null);

        $this->assertDatabaseHas('debts', [
            'title' => 'No period loan',
            'borrower_id' => $creator->id,
            'period' => null,
            'due_date' => '2026-07-15',
            'legalization_requested' => false,
        ]);

    }

    public function test_pair_debt_allows_missing_due_date_and_disabled_legal_evidence_mode_by_default(): void
    {
        [$creator, $pair] = $this->makePair();

        Sanctum::actingAs($creator);

        $disabledResponse = $this->postJson('/api/pairs/'.$pair->id.'/debts', [
            'title' => 'Documented loan',
            'amount' => '100.00',
            'mode' => DebtModeEnum::COLLECT_ONLY->value,
            'due_date' => '2026-06-30',
            'legalization_requested' => false,
        ]);

        $disabledResponse->assertCreated()
            ->assertJsonPath('data.legalization_requested', false);

        $this->postJson('/api/pairs/'.$pair->id.'/debts', [
            'title' => 'Documented loan',
            'amount' => '100.00',
            'mode' => DebtModeEnum::COLLECT_ONLY->value,
        ])
            ->assertCreated()
            ->assertJsonPath('data.due_date', null)
            ->assertJsonPath('data.legalization_requested', false);

        $this->assertDatabaseHas('debts', [
            'title' => 'Documented loan',
            'due_date' => null,
            'legalization_requested' => false,
        ]);
    }

    public function test_pair_debt_legal_evidence_mode_is_optional_by_default_and_accepts_opt_in(): void
    {
        [$creator, $pair] = $this->makePair();

        Sanctum::actingAs($creator);

        $plainDebt = $this->postJson('/api/pairs/'.$pair->id.'/debts', [
            'title' => 'Plain loan',
            'amount' => '100.00',
            'mode' => DebtModeEnum::COLLECT_ONLY->value,
            'due_date' => '2026-06-30',
        ]);

        $plainDebt->assertCreated()
            ->assertJsonPath('data.legalization_requested', false);

        $this->assertDatabaseHas('debts', [
            'id' => (int) $plainDebt->json('data.id'),
            'legalization_requested' => false,
        ]);

        $legalDebt = $this->postJson('/api/pairs/'.$pair->id.'/debts', [
            'title' => 'Legal loan',
            'amount' => '100.00',
            'mode' => DebtModeEnum::COLLECT_ONLY->value,
            'due_date' => '2026-06-30',
            'legalization_requested' => true,
        ]);

        $legalDebt->assertCreated()
            ->assertJsonPath('data.legalization_requested', true);
    }

    public function test_pair_debt_legal_evidence_mode_can_be_required_by_config(): void
    {
        config()->set('obligations.legalization.pair_required', true);

        [$creator, $pair] = $this->makePair();

        Sanctum::actingAs($creator);

        $this->postJson('/api/pairs/'.$pair->id.'/debts', [
            'title' => 'Disabled legal loan',
            'amount' => '100.00',
            'mode' => DebtModeEnum::COLLECT_ONLY->value,
            'due_date' => '2026-06-30',
            'legalization_requested' => false,
        ])
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['legalization_requested']);

        $this->postJson('/api/pairs/'.$pair->id.'/debts', [
            'title' => 'Required legal loan',
            'amount' => '100.00',
            'mode' => DebtModeEnum::COLLECT_ONLY->value,
            'due_date' => '2026-06-30',
        ])
            ->assertCreated()
            ->assertJsonPath('data.legalization_requested', true);
    }

    public function test_pair_debt_legal_evidence_mode_is_stored_and_in_acceptance_document(): void
    {
        [$creator, $pair] = $this->makePair();
        $counterparty = User::query()->findOrFail($pair->otherUserId((int) $creator->id));

        Sanctum::actingAs($creator);

        $createResponse = $this->postJson('/api/pairs/'.$pair->id.'/debts', [
            'title' => 'Documented loan',
            'amount' => '100.00',
            'mode' => DebtModeEnum::COLLECT_ONLY->value,
            'due_date' => '2026-06-30',
            'legalization_requested' => true,
        ]);

        $createResponse->assertCreated()
            ->assertJsonPath('data.due_date', '2026-06-30')
            ->assertJsonPath('data.legalization_requested', true);

        $debtId = (int) $createResponse->json('data.id');

        $this->assertDatabaseHas('debts', [
            'id' => $debtId,
            'due_date' => '2026-06-30',
            'legalization_requested' => true,
        ]);

        $this->postJson('/api/pairs/'.$pair->id.'/debts/'.$debtId.'/finalize')
            ->assertOk()
            ->assertJsonPath('data.legalization_requested', true);

        Sanctum::actingAs($counterparty);

        $this->getJson('/api/pairs/'.$pair->id.'/debts/'.$debtId)
            ->assertOk()
            ->assertJsonPath('data.legalization_requested', true)
            ->assertJsonPath('data.acceptance_document.due_date', '2026-06-30')
            ->assertJsonPath('data.acceptance_document.legalization_requested', true)
            ->assertJsonPath('data.acceptance_document.legal_evidence_eligible', true);
    }

    public function test_only_the_pair_debt_creator_can_finalize_it(): void
    {
        [$creator, $pair] = $this->makePair();
        $counterparty = User::query()->findOrFail($pair->otherUserId((int) $creator->id));

        Sanctum::actingAs($creator);
        $debtId = (int) $this->postJson('/api/pairs/'.$pair->id.'/debts', [
            'title' => 'Creator controlled debt',
            'amount' => '100.00',
            'mode' => DebtModeEnum::REPAY_EXACT->value,
        ])->assertCreated()->json('data.id');

        Sanctum::actingAs($counterparty);
        $this->postJson('/api/pairs/'.$pair->id.'/debts/'.$debtId.'/finalize')
            ->assertForbidden()
            ->assertJsonPath('code', 'debt.only_creator_allowed');

        $this->assertDatabaseHas('debts', [
            'id' => $debtId,
            'status' => DebtStatusEnum::DRAFT->value,
            'finalized_at' => null,
        ]);

        Sanctum::actingAs($creator);
        $this->postJson('/api/pairs/'.$pair->id.'/debts/'.$debtId.'/finalize')->assertOk();

        Sanctum::actingAs($counterparty);
        $this->postJson('/api/pairs/'.$pair->id.'/debts/'.$debtId.'/finalize')
            ->assertForbidden()
            ->assertJsonPath('code', 'debt.only_creator_allowed');
    }

    /**
     * @return array{0:User,1:Pair}
     */
    private function makePair(): array
    {
        $creator = User::factory()->create();
        $counterparty = User::factory()->create();

        $pair = Pair::query()->create([
            'user_min_id' => min($creator->id, $counterparty->id),
            'user_max_id' => max($creator->id, $counterparty->id),
        ]);

        return [$creator, $pair];
    }
}
