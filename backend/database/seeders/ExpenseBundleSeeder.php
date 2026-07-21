<?php

declare(strict_types=1);

namespace Database\Seeders;

use App\Domain\Expenses\Enums\ExpenseStatusEnum;
use App\Domain\Expenses\Models\Expense;
use App\Domain\ExpenseBundles\Enums\ExpenseBundleStatusEnum;
use App\Domain\ExpenseBundles\Models\ExpenseBundle;
use App\Domain\Obligations\Enums\ObligationSourceTypeEnum;
use App\Domain\Obligations\Enums\ObligationStatusEnum;
use App\Domain\Obligations\Models\Obligation;
use App\Domain\Obligations\Models\ObligationPayment;
use App\Domain\Obligations\Models\ObligationPaymentAllocation;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Enums\SplitTypeEnum;
use Illuminate\Database\Seeder;
use Illuminate\Support\Carbon;

final class ExpenseBundleSeeder extends Seeder
{
    public function run(): void
    {
        // Assumptions for local/dev seeding:
        // - group with id=1 exists
        // - users 1..4 exist

        // Bundle 1: Draft bundle with draft expenses
        $draftBundle = ExpenseBundle::query()->create([
            'group_id' => 1,
            'creator_id' => 1,
            'title' => 'Draft bundle: Weekend plan',
            'note' => 'Draft bundle example',
            'status' => ExpenseBundleStatusEnum::DRAFT,
            'finalized_at' => null,
            'settled_at' => null,
        ]);

        $draftExpense1 = Expense::query()->create([
            'scope_type' => ScopeTypeEnum::GROUP,
            'scope_id' => 1,
            'creator_id' => 1,
            'paid_by_user_id' => null,
            'title' => 'Draft: Hotel booking',
            'note' => null,
            'due_date' => Carbon::now()->addDays(14)->toDateString(),
            'status' => ExpenseStatusEnum::DRAFT,
            'split_type' => SplitTypeEnum::EQUAL,
            'planned_amount' => 300000,
            'bundle_id' => $draftBundle->id,
            'total_paid' => 0,
            'finalized_at' => null,
            'settled_at' => null,
        ]);

        $draftExpense2 = Expense::query()->create([
            'scope_type' => ScopeTypeEnum::GROUP,
            'scope_id' => 1,
            'creator_id' => 2,
            'paid_by_user_id' => null,
            'title' => 'Draft: Transport estimate',
            'note' => 'Still deciding',
            'due_date' => Carbon::now()->addDays(14)->toDateString(),
            'status' => ExpenseStatusEnum::DRAFT,
            'split_type' => SplitTypeEnum::CUSTOM,
            'planned_amount' => 120000,
            'bundle_id' => $draftBundle->id,
            'total_paid' => 0,
            'finalized_at' => null,
            'settled_at' => null,
        ]);

        $draftBundle->expenses()->attach([$draftExpense1->id, $draftExpense2->id]);

        // Bundle 2: Active bundle with active expenses
        $activeBundle = ExpenseBundle::query()->create([
            'group_id' => 1,
            'creator_id' => 2,
            'title' => 'Active bundle: Trip to Samarkand',
            'note' => 'Multiple expenses grouped together',
            'status' => ExpenseBundleStatusEnum::ACTIVE,
            'finalized_at' => Carbon::now()->subDays(2),
            'settled_at' => null,
        ]);

        $activeExpense1 = Expense::query()->create([
            'scope_type' => ScopeTypeEnum::GROUP,
            'scope_id' => 1,
            'creator_id' => 2,
            'paid_by_user_id' => 2,
            'title' => 'Active: Train tickets',
            'note' => null,
            'due_date' => Carbon::now()->subDays(10)->toDateString(),
            'status' => ExpenseStatusEnum::ACTIVE,
            'split_type' => SplitTypeEnum::EQUAL,
            'planned_amount' => 240000,
            'bundle_id' => $activeBundle->id,
            'total_paid' => 40000,
            'finalized_at' => Carbon::now()->subDays(1),
            'settled_at' => null,
        ]);

        // Obligations for ACTIVE expense (OPEN)
        // Assumption: participants are users 1..4, payer is paid_by_user_id.
        Obligation::query()->create([
            'scope_type' => ScopeTypeEnum::GROUP,
            'scope_id' => 1,
            'source_type' => ObligationSourceTypeEnum::EXPENSE,
            'source_id' => (int) $activeExpense1->id,
            'creditor_id' => 2,
            'debtor_id' => 1,
            'amount' => 60_000,
            'status' => ObligationStatusEnum::OPEN,
            'settled_at' => null,
        ]);

        Obligation::query()->create([
            'scope_type' => ScopeTypeEnum::GROUP,
            'scope_id' => 1,
            'source_type' => ObligationSourceTypeEnum::EXPENSE,
            'source_id' => (int) $activeExpense1->id,
            'creditor_id' => 2,
            'debtor_id' => 3,
            'amount' => 60_000,
            'status' => ObligationStatusEnum::OPEN,
            'settled_at' => null,
        ]);

        Obligation::query()->create([
            'scope_type' => ScopeTypeEnum::GROUP,
            'scope_id' => 1,
            'source_type' => ObligationSourceTypeEnum::EXPENSE,
            'source_id' => (int) $activeExpense1->id,
            'creditor_id' => 2,
            'debtor_id' => 4,
            'amount' => 60_000,
            'status' => ObligationStatusEnum::OPEN,
            'settled_at' => null,
        ]);

        $activeExpense2 = Expense::query()->create([
            'scope_type' => ScopeTypeEnum::GROUP,
            'scope_id' => 1,
            'creator_id' => 3,
            'paid_by_user_id' => 3,
            'title' => 'Active: Museum tickets',
            'note' => 'Custom shares example',
            'due_date' => Carbon::now()->subDays(3)->toDateString(),
            'status' => ExpenseStatusEnum::ACTIVE,
            'split_type' => SplitTypeEnum::CUSTOM,
            'planned_amount' => 90000,
            'bundle_id' => $activeBundle->id,
            'total_paid' => 0,
            'finalized_at' => Carbon::now()->subHours(10),
            'settled_at' => null,
        ]);

        // Obligations for ACTIVE expense (OPEN) - custom split example
        Obligation::query()->create([
            'scope_type' => ScopeTypeEnum::GROUP,
            'scope_id' => 1,
            'source_type' => ObligationSourceTypeEnum::EXPENSE,
            'source_id' => (int) $activeExpense2->id,
            'creditor_id' => 3,
            'debtor_id' => 1,
            'amount' => 20_000,
            'status' => ObligationStatusEnum::OPEN,
            'settled_at' => null,
        ]);

        Obligation::query()->create([
            'scope_type' => ScopeTypeEnum::GROUP,
            'scope_id' => 1,
            'source_type' => ObligationSourceTypeEnum::EXPENSE,
            'source_id' => (int) $activeExpense2->id,
            'creditor_id' => 3,
            'debtor_id' => 2,
            'amount' => 30_000,
            'status' => ObligationStatusEnum::OPEN,
            'settled_at' => null,
        ]);

        Obligation::query()->create([
            'scope_type' => ScopeTypeEnum::GROUP,
            'scope_id' => 1,
            'source_type' => ObligationSourceTypeEnum::EXPENSE,
            'source_id' => (int) $activeExpense2->id,
            'creditor_id' => 3,
            'debtor_id' => 4,
            'amount' => 10_000,
            'status' => ObligationStatusEnum::OPEN,
            'settled_at' => null,
        ]);

        $activeBundle->expenses()->attach([$activeExpense1->id, $activeExpense2->id]);

        // Bundle 3: Settled bundle with settled expenses
        $settledBundle = ExpenseBundle::query()->create([
            'group_id' => 1,
            'creator_id' => 4,
            'title' => 'Settled bundle: Wedding costs',
            'note' => null,
            'status' => ExpenseBundleStatusEnum::SETTLED,
            'finalized_at' => Carbon::now()->subDays(14),
            'settled_at' => Carbon::now()->subDays(10),
        ]);

        $settledExpense1 = Expense::query()->create([
            'scope_type' => ScopeTypeEnum::GROUP,
            'scope_id' => 1,
            'creator_id' => 4,
            'paid_by_user_id' => 4,
            'title' => 'Settled: Venue deposit',
            'note' => null,
            'due_date' => Carbon::now()->subDays(11)->toDateString(),
            'status' => ExpenseStatusEnum::SETTLED,
            'split_type' => SplitTypeEnum::EQUAL,
            'planned_amount' => 500000,
            'bundle_id' => $settledBundle->id,
            'total_paid' => 500000,
            'finalized_at' => Carbon::now()->subDays(13),
            'settled_at' => Carbon::now()->subDays(11),
        ]);

        // Obligations for SETTLED expense (SETTLED)
        $settledAt1 = $settledExpense1->settled_at;

        $ob1 = Obligation::query()->create([
            'scope_type' => ScopeTypeEnum::GROUP,
            'scope_id' => 1,
            'source_type' => ObligationSourceTypeEnum::EXPENSE,
            'source_id' => (int) $settledExpense1->id,
            'creditor_id' => 4,
            'debtor_id' => 1,
            'amount' => 125000,
            'status' => ObligationStatusEnum::SETTLED,
            'settled_at' => $settledAt1,
        ]);

        $ob2 = Obligation::query()->create([
            'scope_type' => ScopeTypeEnum::GROUP,
            'scope_id' => 1,
            'source_type' => ObligationSourceTypeEnum::EXPENSE,
            'source_id' => (int) $settledExpense1->id,
            'creditor_id' => 4,
            'debtor_id' => 2,
            'amount' => 125000,
            'status' => ObligationStatusEnum::SETTLED,
            'settled_at' => $settledAt1,
        ]);

        $ob3 = Obligation::query()->create([
            'scope_type' => ScopeTypeEnum::GROUP,
            'scope_id' => 1,
            'source_type' => ObligationSourceTypeEnum::EXPENSE,
            'source_id' => (int) $settledExpense1->id,
            'creditor_id' => 4,
            'debtor_id' => 3,
            'amount' => 125000,
            'status' => ObligationStatusEnum::SETTLED,
            'settled_at' => $settledAt1,
        ]);

        foreach ([$ob1, $ob2, $ob3] as $ob) {
            $payment = ObligationPayment::query()->create([
                'scope_type' => ScopeTypeEnum::GROUP->value,
                'scope_id' => 1,
                'payer_id' => (int) $ob->debtor_id,
                'amount' => (int) $ob->amount,
                'paid_at' => $settledAt1,
                'idempotency_key' => null,
            ]);

            ObligationPaymentAllocation::query()->create([
                'payment_id' => (int) $payment->id,
                'obligation_id' => (int) $ob->id,
                'amount' => (int) $ob->amount,
            ]);
        }

        $settledExpense2 = Expense::query()->create([
            'scope_type' => ScopeTypeEnum::GROUP,
            'scope_id' => 1,
            'creator_id' => 1,
            'paid_by_user_id' => 1,
            'title' => 'Settled: Flowers',
            'note' => null,
            'due_date' => Carbon::now()->subDays(10)->toDateString(),
            'status' => ExpenseStatusEnum::SETTLED,
            'split_type' => SplitTypeEnum::CUSTOM,
            'planned_amount' => 150000,
            'bundle_id' => $settledBundle->id,
            'total_paid' => 150000,
            'finalized_at' => Carbon::now()->subDays(12),
            'settled_at' => Carbon::now()->subDays(10),
        ]);

        // Obligations for SETTLED expense (SETTLED) - custom split example
        $settledAt2 = $settledExpense2->settled_at;

        $ob4 = Obligation::query()->create([
            'scope_type' => ScopeTypeEnum::GROUP,
            'scope_id' => 1,
            'source_type' => ObligationSourceTypeEnum::EXPENSE,
            'source_id' => (int) $settledExpense2->id,
            'creditor_id' => 1,
            'debtor_id' => 2,
            'amount' => 50000,
            'status' => ObligationStatusEnum::SETTLED,
            'settled_at' => $settledAt2,
        ]);

        $ob5 = Obligation::query()->create([
            'scope_type' => ScopeTypeEnum::GROUP,
            'scope_id' => 1,
            'source_type' => ObligationSourceTypeEnum::EXPENSE,
            'source_id' => (int) $settledExpense2->id,
            'creditor_id' => 1,
            'debtor_id' => 3,
            'amount' => 30000,
            'status' => ObligationStatusEnum::SETTLED,
            'settled_at' => $settledAt2,
        ]);

        $ob6 = Obligation::query()->create([
            'scope_type' => ScopeTypeEnum::GROUP,
            'scope_id' => 1,
            'source_type' => ObligationSourceTypeEnum::EXPENSE,
            'source_id' => (int) $settledExpense2->id,
            'creditor_id' => 1,
            'debtor_id' => 4,
            'amount' => 20000,
            'status' => ObligationStatusEnum::SETTLED,
            'settled_at' => $settledAt2,
        ]);

        foreach ([$ob4, $ob5, $ob6] as $ob) {
            $payment = ObligationPayment::query()->create([
                'scope_type' => ScopeTypeEnum::GROUP->value,
                'scope_id' => 1,
                'payer_id' => (int) $ob->debtor_id,
                'amount' => (int) $ob->amount,
                'paid_at' => $settledAt2,
                'idempotency_key' => null,
            ]);

            ObligationPaymentAllocation::query()->create([
                'payment_id' => (int) $payment->id,
                'obligation_id' => (int) $ob->id,
                'amount' => (int) $ob->amount,
            ]);
        }

        $settledBundle->expenses()->attach([$settledExpense1->id, $settledExpense2->id]);
    }
}
