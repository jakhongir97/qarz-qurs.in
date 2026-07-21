<?php

declare(strict_types=1);

namespace Database\Seeders;

use App\Domain\Expenses\Enums\ExpenseStatusEnum;
use App\Domain\Expenses\Models\Expense;
use App\Domain\Obligations\Enums\ObligationSourceTypeEnum;
use App\Domain\Obligations\Enums\ObligationStatusEnum;
use App\Domain\Obligations\Models\Obligation;
use App\Domain\Obligations\Models\ObligationPayment;
use App\Domain\Obligations\Models\ObligationPaymentAllocation;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Enums\SplitTypeEnum;
use Illuminate\Database\Seeder;
use Illuminate\Support\Carbon;

final class ExpenseSeeder extends Seeder
{
    public function run(): void
    {
        // Assumptions for local/dev seeding:
        // - group with id=1 exists
        // - pair with id=1 exists
        // - users 1..4 exist

        /**
         * GROUP expenses (scope_id = 1)
         */

        // 1) Draft, equal split, not paid yet
        Expense::query()->create([
            'scope_type' => ScopeTypeEnum::GROUP,
            'scope_id' => 1,
            'creator_id' => 1,
            'paid_by_user_id' => null,
            'title' => 'Draft: Dinner plan',
            'note' => 'Draft expense, editable',
            'due_date' => Carbon::now()->addDays(14)->toDateString(),
            'status' => ExpenseStatusEnum::DRAFT,
            'split_type' => SplitTypeEnum::EQUAL,
            'planned_amount' => 120000,
            'bundle_id' => null,
            'total_paid' => 0,
            'finalized_at' => null,
            'settled_at' => null,
        ]);

        // 2) Active, equal split, paid by a specific user, partially paid
        Expense::query()->create([
            'scope_type' => ScopeTypeEnum::GROUP,
            'scope_id' => 1,
            'creator_id' => 1,
            'paid_by_user_id' => 2,
            'title' => 'Active: Taxi after party',
            'note' => 'Shares locked, payments allowed',
            'due_date' => Carbon::now()->subDays(20)->toDateString(),
            'status' => ExpenseStatusEnum::ACTIVE,
            'split_type' => SplitTypeEnum::EQUAL,
            'planned_amount' => 80000,
            'bundle_id' => null,
            'total_paid' => 20000,
            'finalized_at' => Carbon::now()->subDays(1),
            'settled_at' => null,
        ]);

        // 3) Active, custom split, finalized (still active), nothing paid yet
        Expense::query()->create([
            'scope_type' => ScopeTypeEnum::GROUP,
            'scope_id' => 1,
            'creator_id' => 2,
            'paid_by_user_id' => 3,
            'title' => 'Active: Gift with custom shares',
            'note' => 'Custom split example',
            'due_date' => Carbon::now()->addDays(10)->toDateString(),
            'status' => ExpenseStatusEnum::ACTIVE,
            'split_type' => SplitTypeEnum::CUSTOM,
            'planned_amount' => 200000,
            'bundle_id' => null,
            'total_paid' => 0,
            'finalized_at' => Carbon::now()->subHours(6),
            'settled_at' => null,
        ]);

        // 4) Settled, equal split, fully paid
        $settledGroupExpense = Expense::query()->create([
            'scope_type' => ScopeTypeEnum::GROUP,
            'scope_id' => 1,
            'creator_id' => 3,
            'paid_by_user_id' => 3,
            'title' => 'Settled: Office snacks',
            'note' => null,
            'due_date' => Carbon::now()->subDays(5)->toDateString(),
            'status' => ExpenseStatusEnum::SETTLED,
            'split_type' => SplitTypeEnum::EQUAL,
            'planned_amount' => 60000,
            'bundle_id' => null,
            'total_paid' => 60000,
            'finalized_at' => Carbon::now()->subDays(7),
            'settled_at' => Carbon::now()->subDays(5),
        ]);

        // Obligations for SETTLED group expense (SETTLED)
        // Assumption: participants are users 1..4, payer is paid_by_user_id=3.
        $settledAtGroup = $settledGroupExpense->settled_at;

        $groupOb1 = Obligation::query()->create([
            'scope_type' => ScopeTypeEnum::GROUP,
            'scope_id' => 1,
            'source_type' => ObligationSourceTypeEnum::EXPENSE,
            'source_id' => (int) $settledGroupExpense->id,
            'creditor_id' => 3,
            'debtor_id' => 1,
            'amount' => 20000,
            'status' => ObligationStatusEnum::SETTLED,
            'settled_at' => $settledAtGroup,
        ]);

        $groupOb2 = Obligation::query()->create([
            'scope_type' => ScopeTypeEnum::GROUP,
            'scope_id' => 1,
            'source_type' => ObligationSourceTypeEnum::EXPENSE,
            'source_id' => (int) $settledGroupExpense->id,
            'creditor_id' => 3,
            'debtor_id' => 2,
            'amount' => 20000,
            'status' => ObligationStatusEnum::SETTLED,
            'settled_at' => $settledAtGroup,
        ]);

        $groupOb3 = Obligation::query()->create([
            'scope_type' => ScopeTypeEnum::GROUP,
            'scope_id' => 1,
            'source_type' => ObligationSourceTypeEnum::EXPENSE,
            'source_id' => (int) $settledGroupExpense->id,
            'creditor_id' => 3,
            'debtor_id' => 4,
            'amount' => 20000,
            'status' => ObligationStatusEnum::SETTLED,
            'settled_at' => $settledAtGroup,
        ]);

        // Payments + allocations to actually settle obligations (remainingAmount() becomes 0)
        foreach ([$groupOb1, $groupOb2, $groupOb3] as $ob) {
            $payment = ObligationPayment::query()->create([
                'scope_type' => ScopeTypeEnum::GROUP->value,
                'scope_id' => 1,
                'payer_id' => (int) $ob->debtor_id,
                'amount' => (int) $ob->amount,
                'paid_at' => $settledAtGroup,
                'idempotency_key' => null,
            ]);

            ObligationPaymentAllocation::query()->create([
                'payment_id' => (int) $payment->id,
                'obligation_id' => (int) $ob->id,
                'amount' => (int) $ob->amount,
            ]);
        }

        // 5) Closed, custom split, closed manually (may or may not be fully paid)
        Expense::query()->create([
            'scope_type' => ScopeTypeEnum::GROUP,
            'scope_id' => 1,
            'creator_id' => 4,
            'paid_by_user_id' => 4,
            'title' => 'Closed: Cancelled reservation fee',
            'note' => 'Closed by creator',
            'due_date' => Carbon::now()->subDays(2)->toDateString(),
            'status' => ExpenseStatusEnum::CLOSED,
            'split_type' => SplitTypeEnum::CUSTOM,
            'planned_amount' => 50000,
            'bundle_id' => null,
            'total_paid' => 10000,
            'finalized_at' => Carbon::now()->subDays(3),
            'settled_at' => null,
        ]);

        /**
         * PAIR expenses (scope_id = 1)
         */

        // 6) Active pair expense, equal split
        Expense::query()->create([
            'scope_type' => ScopeTypeEnum::PAIR,
            'scope_id' => 1,
            'creator_id' => 1,
            'paid_by_user_id' => 1,
            'title' => 'Pair: Lunch',
            'note' => 'Simple pair expense',
            'due_date' => Carbon::now()->addDays(7)->toDateString(),
            'status' => ExpenseStatusEnum::ACTIVE,
            'split_type' => SplitTypeEnum::EQUAL,
            'planned_amount' => 30000,
            'bundle_id' => null,
            'total_paid' => 0,
            'finalized_at' => Carbon::now()->subHours(2),
            'settled_at' => null,
        ]);

        // 7) Settled pair expense, custom split
        $settledPairExpense = Expense::query()->create([
            'scope_type' => ScopeTypeEnum::PAIR,
            'scope_id' => 1,
            'creator_id' => 2,
            'paid_by_user_id' => 2,
            'title' => 'Pair: Shared subscription',
            'note' => 'Custom split in pair context',
            'due_date' => Carbon::now()->subDays(10)->toDateString(),
            'status' => ExpenseStatusEnum::SETTLED,
            'split_type' => SplitTypeEnum::CUSTOM,
            'planned_amount' => 100000,
            'bundle_id' => null,
            'total_paid' => 100000,
            'finalized_at' => Carbon::now()->subDays(12),
            'settled_at' => Carbon::now()->subDays(10),
        ]);

        // Obligations for SETTLED pair expense (SETTLED)
        // Pair participants assumed to be users 1 and 2, payer is paid_by_user_id=2.
        $settledAtPair = $settledPairExpense->settled_at;

        $pairOb = Obligation::query()->create([
            'scope_type' => ScopeTypeEnum::PAIR,
            'scope_id' => 1,
            'source_type' => ObligationSourceTypeEnum::EXPENSE,
            'source_id' => (int) $settledPairExpense->id,
            'creditor_id' => 2,
            'debtor_id' => 1,
            'amount' => 100000,
            'status' => ObligationStatusEnum::SETTLED,
            'settled_at' => $settledAtPair,
        ]);

        $pairPayment = ObligationPayment::query()->create([
            'scope_type' => ScopeTypeEnum::PAIR->value,
            'scope_id' => 1,
            'payer_id' => 1,
            'amount' => 100000,
            'paid_at' => $settledAtPair,
            'idempotency_key' => null,
        ]);

        ObligationPaymentAllocation::query()->create([
            'payment_id' => (int) $pairPayment->id,
            'obligation_id' => (int) $pairOb->id,
            'amount' => 100000,
        ]);
    }
}
