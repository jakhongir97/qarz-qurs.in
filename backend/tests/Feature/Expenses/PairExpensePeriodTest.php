<?php

declare(strict_types=1);

namespace Tests\Feature\Expenses;

use App\Domain\Admin\Actions\FeatureFlagResolver;
use App\Domain\Admin\Models\FeatureFlag;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Users\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

final class PairExpensePeriodTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();

        config()->set('obligations.netting.pair_same_currency_enabled', false);
        config()->set('obligations.legalization.pair_required', false);
        app(FeatureFlagResolver::class)->forget('obligations.legalization.pair_required');
    }

    public function test_pair_expense_period_is_optional_and_returned_in_responses(): void
    {
        [$creator, $pair] = $this->makePair();

        Sanctum::actingAs($creator);

        $createResponse = $this->postJson('/api/pairs/'.$pair->id.'/expenses', [
            'title' => 'Shared rent',
            'amount' => '100.00',
            'period' => 'April 2026',
            'due_date' => '2026-06-30',
        ]);

        $createResponse->assertCreated()
            ->assertJsonPath('data.period', 'April 2026')
            ->assertJsonPath('data.legalization_requested', false);

        $expenseId = (int) $createResponse->json('data.id');

        $this->assertDatabaseHas('expenses', [
            'id' => $expenseId,
            'creator_id' => $creator->id,
            'period' => 'April 2026',
            'due_date' => '2026-06-30',
            'legalization_requested' => false,
        ]);

        $this->getJson('/api/pairs/'.$pair->id.'/expenses')
            ->assertOk()
            ->assertJsonPath('data.0.period', 'April 2026')
            ->assertJsonPath('data.0.legalization_requested', false);

        $this->getJson('/api/pairs/'.$pair->id.'/expenses/'.$expenseId)
            ->assertOk()
            ->assertJsonPath('data.period', 'April 2026')
            ->assertJsonPath('data.legalization_requested', false);

        $this->postJson('/api/pairs/'.$pair->id.'/expenses/'.$expenseId.'/finalize')
            ->assertOk()
            ->assertJsonPath('data.period', 'April 2026')
            ->assertJsonPath('data.legalization_requested', false);

        $this->postJson('/api/pairs/'.$pair->id.'/expenses', [
            'title' => 'No period expense',
            'amount' => '25.00',
            'due_date' => '2026-07-15',
        ])->assertCreated()
            ->assertJsonPath('data.period', null);

        $this->assertDatabaseHas('expenses', [
            'title' => 'No period expense',
            'creator_id' => $creator->id,
            'period' => null,
            'due_date' => '2026-07-15',
            'legalization_requested' => false,
        ]);
    }

    public function test_pair_expense_allows_missing_due_date_and_disabled_legal_evidence_mode_by_default(): void
    {
        [$creator, $pair] = $this->makePair();

        Sanctum::actingAs($creator);

        $disabledResponse = $this->postJson('/api/pairs/'.$pair->id.'/expenses', [
            'title' => 'Documented rent',
            'amount' => '200.00',
            'due_date' => '2026-06-30',
            'legalization_requested' => false,
        ]);

        $disabledResponse->assertCreated()
            ->assertJsonPath('data.legalization_requested', false);

        $this->postJson('/api/pairs/'.$pair->id.'/expenses', [
            'title' => 'Documented rent',
            'amount' => '200.00',
        ])
            ->assertCreated()
            ->assertJsonPath('data.due_date', null)
            ->assertJsonPath('data.legalization_requested', false);

        $this->assertDatabaseHas('expenses', [
            'title' => 'Documented rent',
            'due_date' => null,
            'legalization_requested' => false,
        ]);
    }

    public function test_pair_expense_legal_evidence_mode_is_optional_by_default_and_accepts_opt_in(): void
    {
        [$creator, $pair] = $this->makePair();

        Sanctum::actingAs($creator);

        $plainExpense = $this->postJson('/api/pairs/'.$pair->id.'/expenses', [
            'title' => 'Plain rent',
            'amount' => '200.00',
            'due_date' => '2026-06-30',
        ]);

        $plainExpense->assertCreated()
            ->assertJsonPath('data.legalization_requested', false);

        $this->assertDatabaseHas('expenses', [
            'id' => (int) $plainExpense->json('data.id'),
            'legalization_requested' => false,
        ]);

        $legalExpense = $this->postJson('/api/pairs/'.$pair->id.'/expenses', [
            'title' => 'Legal rent',
            'amount' => '200.00',
            'due_date' => '2026-06-30',
            'legalization_requested' => true,
        ]);

        $legalExpense->assertCreated()
            ->assertJsonPath('data.legalization_requested', true);
    }

    public function test_pair_expense_legal_evidence_mode_can_be_required_by_config(): void
    {
        config()->set('obligations.legalization.pair_required', true);

        [$creator, $pair] = $this->makePair();

        Sanctum::actingAs($creator);

        $this->postJson('/api/pairs/'.$pair->id.'/expenses', [
            'title' => 'Disabled legal rent',
            'amount' => '200.00',
            'due_date' => '2026-06-30',
            'legalization_requested' => false,
        ])
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['legalization_requested']);

        $this->postJson('/api/pairs/'.$pair->id.'/expenses', [
            'title' => 'Required legal rent',
            'amount' => '200.00',
            'due_date' => '2026-06-30',
        ])
            ->assertCreated()
            ->assertJsonPath('data.legalization_requested', true);
    }

    public function test_pair_expense_legal_evidence_mode_can_be_required_by_dashboard_feature_flag(): void
    {
        FeatureFlag::query()->create([
            'key' => 'obligations.legalization.pair_required',
            'name' => 'Pair legal evidence required',
            'description' => 'Requires legal evidence mode for pair obligations.',
            'enabled' => true,
            'default_enabled' => false,
            'metadata' => ['config_path' => 'obligations.legalization.pair_required'],
        ]);

        [$creator, $pair] = $this->makePair();

        Sanctum::actingAs($creator);

        $this->postJson('/api/pairs/'.$pair->id.'/expenses', [
            'title' => 'Dashboard required rent',
            'amount' => '200.00',
            'due_date' => '2026-06-30',
            'legalization_requested' => false,
        ])
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['legalization_requested']);

        $this->postJson('/api/pairs/'.$pair->id.'/expenses', [
            'title' => 'Dashboard required rent',
            'amount' => '200.00',
            'due_date' => '2026-06-30',
        ])
            ->assertCreated()
            ->assertJsonPath('data.legalization_requested', true);
    }

    public function test_pair_expense_legal_evidence_mode_is_stored_and_in_acceptance_document(): void
    {
        [$creator, $pair] = $this->makePair();
        $counterparty = User::query()->findOrFail($pair->otherUserId((int) $creator->id));

        Sanctum::actingAs($creator);

        $createResponse = $this->postJson('/api/pairs/'.$pair->id.'/expenses', [
            'title' => 'Documented rent',
            'amount' => '200.00',
            'due_date' => '2026-06-30',
            'legalization_requested' => true,
        ]);

        $createResponse->assertCreated()
            ->assertJsonPath('data.due_date', '2026-06-30')
            ->assertJsonPath('data.legalization_requested', true);

        $expenseId = (int) $createResponse->json('data.id');

        $this->assertDatabaseHas('expenses', [
            'id' => $expenseId,
            'due_date' => '2026-06-30',
            'legalization_requested' => true,
        ]);

        $this->postJson('/api/pairs/'.$pair->id.'/expenses/'.$expenseId.'/finalize')
            ->assertOk()
            ->assertJsonPath('data.legalization_requested', true);

        Sanctum::actingAs($counterparty);

        $this->getJson('/api/pairs/'.$pair->id.'/expenses/'.$expenseId)
            ->assertOk()
            ->assertJsonPath('data.legalization_requested', true)
            ->assertJsonPath('data.acceptance_document.due_date', '2026-06-30')
            ->assertJsonPath('data.acceptance_document.legalization_requested', true)
            ->assertJsonPath('data.acceptance_document.legal_evidence_eligible', true);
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
