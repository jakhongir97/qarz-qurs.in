<?php

declare(strict_types=1);

namespace Tests\Feature\Payments;

use App\Domain\Debts\Enums\DebtModeEnum;
use App\Domain\Debts\Enums\DebtParticipantStatusEnum;
use App\Domain\Debts\Enums\DebtStatusEnum;
use App\Domain\Debts\Models\Debt;
use App\Domain\Debts\Models\DebtParticipant;
use App\Domain\Groups\Enums\GroupStatusEnum;
use App\Domain\Groups\Models\Group;
use App\Domain\Obligations\Actions\AllocateObligationPaymentCoreAction;
use App\Domain\Obligations\Enums\ObligationSourceTypeEnum;
use App\Domain\Obligations\Enums\ObligationStatusEnum;
use App\Domain\Obligations\Models\Obligation;
use App\Domain\Shared\Enums\CurrencyCodeEnum;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Enums\SplitTypeEnum;
use App\Domain\Users\Models\User;
use Illuminate\Database\Events\QueryExecuted;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Tests\TestCase;

final class ParentSourceSettlementIntegrityTest extends TestCase
{
    use RefreshDatabase;

    public function test_parent_is_settled_only_after_every_sibling_obligation_is_settled(): void
    {
        $borrower = User::factory()->create();
        $firstContributor = User::factory()->create();
        $secondContributor = User::factory()->create();
        $group = Group::query()->create([
            'owner_id' => $borrower->id,
            'title' => 'Settlement lock group',
            'status' => GroupStatusEnum::ACTIVE,
        ]);
        $debt = Debt::query()->create([
            'scope_type' => ScopeTypeEnum::GROUP,
            'scope_id' => $group->id,
            'creator_id' => $borrower->id,
            'borrower_id' => $borrower->id,
            'mode' => DebtModeEnum::COLLECT_ONLY,
            'currency_code' => CurrencyCodeEnum::UZS,
            'title' => 'Two contributors',
            'split_type' => SplitTypeEnum::EQUAL,
            'status' => DebtStatusEnum::ACTIVE,
            'finalized_amount' => '2.00',
            'finalized_at' => now(),
        ]);

        foreach ([$firstContributor, $secondContributor] as $contributor) {
            DebtParticipant::query()->create([
                'debt_id' => $debt->id,
                'user_id' => $contributor->id,
                'planned_amount' => '1.00',
                'status' => DebtParticipantStatusEnum::ACCEPTED,
            ]);
        }

        $first = $this->obligation($debt, $firstContributor, $borrower);
        $second = $this->obligation($debt, $secondContributor, $borrower);
        $allocator = app(AllocateObligationPaymentCoreAction::class);
        $queries = [];
        DB::listen(static function (QueryExecuted $query) use (&$queries): void {
            $queries[] = str_replace(['"', '`'], '', strtolower($query->sql));
        });

        $allocator->execute(
            scopeType: ScopeTypeEnum::GROUP,
            scopeId: (int) $group->id,
            obligationId: (int) $first->id,
            payerId: (int) $firstContributor->id,
            amountMinor: 100,
            idempotencyKey: 'parent-lock-first',
        );

        $sourceLookupIndex = $this->queryIndex($queries, 'select source_type, source_id from obligations');
        $parentLockIndex = $this->queryIndex($queries, 'from debts where id in', $sourceLookupIndex);
        $this->queryIndex($queries, 'from obligations where obligations.id =', $parentLockIndex);

        $this->assertSame(ObligationStatusEnum::SETTLED, $first->refresh()->status);
        $this->assertSame(ObligationStatusEnum::OPEN, $second->refresh()->status);
        $this->assertSame(DebtStatusEnum::ACTIVE, $debt->refresh()->status);

        $allocator->execute(
            scopeType: ScopeTypeEnum::GROUP,
            scopeId: (int) $group->id,
            obligationId: (int) $second->id,
            payerId: (int) $secondContributor->id,
            amountMinor: 100,
            idempotencyKey: 'parent-lock-second',
        );

        $this->assertSame(ObligationStatusEnum::SETTLED, $second->refresh()->status);
        $this->assertSame(DebtStatusEnum::SETTLED, $debt->refresh()->status);
        $this->assertNotNull($debt->settled_at);
    }

    private function obligation(Debt $debt, User $debtor, User $creditor): Obligation
    {
        return Obligation::query()->create([
            'scope_type' => ScopeTypeEnum::GROUP,
            'scope_id' => $debt->scope_id,
            'source_type' => ObligationSourceTypeEnum::DEBT,
            'source_id' => $debt->id,
            'creditor_id' => $creditor->id,
            'debtor_id' => $debtor->id,
            'amount' => 100,
            'currency_code' => CurrencyCodeEnum::UZS,
            'status' => ObligationStatusEnum::OPEN,
        ]);
    }

    /** @param array<int,string> $queries */
    private function queryIndex(array $queries, string $needle, int $after = -1): int
    {
        foreach ($queries as $index => $query) {
            if ($index > $after && str_contains($query, $needle)) {
                return $index;
            }
        }

        $this->fail('Expected query after index '.$after.': '.$needle);
    }
}
