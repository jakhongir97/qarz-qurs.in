<?php

declare(strict_types=1);

namespace Tests\Feature\Expenses;

use App\Domain\ExpenseBundles\Enums\ExpenseBundleStatusEnum;
use App\Domain\ExpenseBundles\Models\ExpenseBundle;
use App\Domain\Groups\Enums\GroupMemberRoleEnum;
use App\Domain\Groups\Enums\GroupMemberStatusEnum;
use App\Domain\Groups\Enums\GroupStatusEnum;
use App\Domain\Groups\Models\Group;
use App\Domain\Groups\Models\GroupMember;
use App\Domain\Obligations\Enums\ObligationSourceTypeEnum;
use App\Domain\Obligations\Models\Obligation;
use App\Domain\Obligations\Models\ObligationPayment;
use App\Domain\Obligations\Models\ObligationPaymentAllocation;
use App\Domain\Payments\Enums\CashPaymentRequestStatusEnum;
use App\Domain\Payments\Models\CashPaymentRequest;
use App\Domain\Payments\Models\CashPaymentRequestAllocation;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Enums\SplitTypeEnum;
use App\Domain\Users\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

final class ExpenseBundleIntegrityTest extends TestCase
{
    use RefreshDatabase;

    public function test_unpaid_finalized_expense_moves_exclusively_into_one_bundle_without_double_obligations(): void
    {
        [$owner, $member, $group] = $this->groupWithMember();
        $expenseId = $this->finalizedAcceptedExpense($owner, $member, $group);

        Sanctum::actingAs($owner);
        $firstBundleId = $this->createBundle($group, 'First bundle');
        $secondBundleId = $this->createBundle($group, 'Second bundle');

        $this->postJson('/api/groups/'.$group->id.'/expense-bundles/'.$firstBundleId.'/items', [
            'expense_ids' => [$expenseId],
        ])->assertOk();

        $this->assertDatabaseHas('expenses', [
            'id' => $expenseId,
            'bundle_id' => $firstBundleId,
        ]);
        $this->assertDatabaseHas('expense_bundle_items', [
            'bundle_id' => $firstBundleId,
            'expense_id' => $expenseId,
        ]);
        $this->assertDatabaseMissing('obligations', [
            'source_type' => ObligationSourceTypeEnum::EXPENSE->value,
            'source_id' => $expenseId,
        ]);

        $this->postJson('/api/groups/'.$group->id.'/expense-bundles/'.$secondBundleId.'/items', [
            'expense_ids' => [$expenseId],
        ])
            ->assertConflict()
            ->assertJsonPath('code', 'expense_bundle.expense_already_bundled');

        $this->postJson('/api/groups/'.$group->id.'/expense-bundles/'.$firstBundleId.'/finalize')
            ->assertOk()
            ->assertJsonPath('data.status', ExpenseBundleStatusEnum::ACTIVE->value)
            ->assertJsonPath('data.obligations_count', 1);

        $this->assertSame(1, Obligation::query()
            ->where('source_type', ObligationSourceTypeEnum::EXPENSE_BUNDLE)
            ->where('source_id', $firstBundleId)
            ->count());
        $this->assertSame(0, Obligation::query()
            ->where('source_type', ObligationSourceTypeEnum::EXPENSE)
            ->where('source_id', $expenseId)
            ->count());
    }

    public function test_expense_with_payment_history_cannot_be_moved_into_bundle(): void
    {
        [$owner, $member, $group] = $this->groupWithMember();
        $expenseId = $this->finalizedAcceptedExpense($owner, $member, $group);
        $obligation = Obligation::query()
            ->where('source_type', ObligationSourceTypeEnum::EXPENSE)
            ->where('source_id', $expenseId)
            ->firstOrFail();
        $payment = ObligationPayment::query()->create([
            'scope_type' => ScopeTypeEnum::GROUP->value,
            'scope_id' => $group->id,
            'payer_id' => $member->id,
            'amount' => 1,
            'paid_at' => now(),
        ]);
        ObligationPaymentAllocation::query()->create([
            'payment_id' => $payment->id,
            'obligation_id' => $obligation->id,
            'amount' => 1,
        ]);

        Sanctum::actingAs($owner);
        $bundleId = $this->createBundle($group, 'Protected history');
        $this->postJson('/api/groups/'.$group->id.'/expense-bundles/'.$bundleId.'/items', [
            'expense_ids' => [$expenseId],
        ])
            ->assertConflict()
            ->assertJsonPath('code', 'expense_bundle.expense_has_payments');

        $this->assertDatabaseHas('expenses', ['id' => $expenseId, 'bundle_id' => null]);
        $this->assertDatabaseHas('obligations', ['id' => $obligation->id]);
    }

    public function test_expense_with_active_cash_reservation_cannot_be_moved_into_bundle(): void
    {
        [$owner, $member, $group] = $this->groupWithMember();
        $expenseId = $this->finalizedAcceptedExpense($owner, $member, $group);
        $obligation = Obligation::query()
            ->where('source_type', ObligationSourceTypeEnum::EXPENSE)
            ->where('source_id', $expenseId)
            ->firstOrFail();
        $cashRequest = CashPaymentRequest::query()->create([
            'scope_type' => ScopeTypeEnum::GROUP,
            'scope_id' => $group->id,
            'payer_id' => $member->id,
            'receiver_id' => $owner->id,
            'amount' => (int) $obligation->amount,
            'currency_code' => $obligation->currency_code,
            'status' => CashPaymentRequestStatusEnum::PENDING,
            'idempotency_key' => (string) \Illuminate\Support\Str::uuid(),
            'requested_at' => now(),
            'expires_at' => now()->addHour(),
        ]);
        $allocation = CashPaymentRequestAllocation::query()->create([
            'cash_payment_request_id' => $cashRequest->id,
            'obligation_id' => $obligation->id,
            'amount' => (int) $obligation->amount,
        ]);

        Sanctum::actingAs($owner);
        $bundleId = $this->createBundle($group, 'Reserved expense');
        $this->postJson('/api/groups/'.$group->id.'/expense-bundles/'.$bundleId.'/items', [
            'expense_ids' => [$expenseId],
        ])
            ->assertConflict()
            ->assertJsonPath('code', 'expense_bundle.expense_has_active_cash_reservation');

        $this->assertDatabaseHas('expenses', ['id' => $expenseId, 'bundle_id' => null]);
        $this->assertDatabaseHas('obligations', ['id' => $obligation->id]);
        $this->assertDatabaseHas('cash_payment_requests', [
            'id' => $cashRequest->id,
            'status' => CashPaymentRequestStatusEnum::PENDING->value,
        ]);
        $this->assertDatabaseHas('cash_payment_request_allocations', ['id' => $allocation->id]);
    }

    public function test_bundle_finalization_waits_for_every_participant_decision(): void
    {
        $owner = User::factory()->create();
        $accepted = User::factory()->create();
        $pending = User::factory()->create();
        $group = Group::query()->create([
            'owner_id' => $owner->id,
            'title' => 'Three-person trip',
            'status' => GroupStatusEnum::ACTIVE,
        ]);

        foreach ([$owner, $accepted, $pending] as $user) {
            GroupMember::query()->create([
                'group_id' => $group->id,
                'user_id' => $user->id,
                'role' => $user->is($owner) ? GroupMemberRoleEnum::OWNER : GroupMemberRoleEnum::MEMBER,
                'status' => GroupMemberStatusEnum::ACTIVE,
                'joined_at' => now(),
            ]);
        }

        Sanctum::actingAs($owner);
        $expenseId = (int) $this->postJson('/api/groups/'.$group->id.'/expenses', [
            'title' => 'Shared dinner',
            'planned_amount' => '120.00',
            'split_type' => SplitTypeEnum::EQUAL->value,
            'participants' => [$accepted->id, $pending->id],
        ])->assertCreated()->json('data.id');
        $this->postJson('/api/groups/'.$group->id.'/expenses/'.$expenseId.'/finalize')->assertOk();

        Sanctum::actingAs($accepted);
        $documentHash = (string) $this->getJson('/api/groups/'.$group->id.'/expenses/'.$expenseId)
            ->assertOk()
            ->json('acceptance_document.content_hash');
        $this->postJson('/api/groups/'.$group->id.'/expenses/'.$expenseId.'/participant-decision', [
            'decision' => 'accept',
            'accepted_obligation_terms' => true,
            'accepted_obligation_document_hash' => $documentHash,
        ])->assertOk();

        Sanctum::actingAs($owner);
        $bundleId = $this->createBundle($group, 'All decisions required');
        $this->postJson('/api/groups/'.$group->id.'/expense-bundles/'.$bundleId.'/items', [
            'expense_ids' => [$expenseId],
        ])->assertOk();

        $this->postJson('/api/groups/'.$group->id.'/expense-bundles/'.$bundleId.'/finalize')
            ->assertConflict()
            ->assertJsonPath('code', 'expense_bundle.participants_pending');

        $this->assertDatabaseHas('expense_bundles', [
            'id' => $bundleId,
            'status' => ExpenseBundleStatusEnum::DRAFT->value,
        ]);
        $this->assertDatabaseMissing('obligations', [
            'source_type' => ObligationSourceTypeEnum::EXPENSE_BUNDLE->value,
            'source_id' => $bundleId,
        ]);
    }

    public function test_only_bundle_creator_can_add_expenses(): void
    {
        [$owner, $member, $group] = $this->groupWithMember();
        $expenseId = $this->finalizedAcceptedExpense($owner, $member, $group);

        Sanctum::actingAs($owner);
        $bundleId = $this->createBundle($group, 'Owner bundle');
        Sanctum::actingAs($member);

        $this->postJson('/api/groups/'.$group->id.'/expense-bundles/'.$bundleId.'/items', [
            'expense_ids' => [$expenseId],
        ])
            ->assertForbidden()
            ->assertJsonPath('code', 'expense_bundle.only_creator_can_edit');

        $this->assertDatabaseHas('expenses', ['id' => $expenseId, 'bundle_id' => null]);
    }

    public function test_noncreator_cannot_create_an_expense_directly_in_another_members_bundle(): void
    {
        [$owner, $member, $group] = $this->groupWithMember();
        Sanctum::actingAs($owner);
        $bundleId = $this->createBundle($group, 'Owner-only draft');

        Sanctum::actingAs($member);
        $this->postJson('/api/groups/'.$group->id.'/expenses', [
            'title' => 'Unauthorized bundled expense',
            'planned_amount' => '20.00',
            'split_type' => SplitTypeEnum::EQUAL->value,
            'bundle_id' => $bundleId,
            'participants' => [$member->id],
        ])
            ->assertForbidden()
            ->assertJsonPath('code', 'expense_bundle.only_creator_can_edit');

        $this->assertDatabaseMissing('expenses', ['title' => 'Unauthorized bundled expense']);
        $this->assertDatabaseMissing('expense_bundle_items', ['bundle_id' => $bundleId]);
    }

    public function test_expense_cannot_be_created_in_a_bundle_after_it_is_finalized(): void
    {
        [$owner, , $group] = $this->groupWithMember();
        Sanctum::actingAs($owner);
        $bundleId = $this->createBundle($group, 'Finalized bundle');
        ExpenseBundle::query()->whereKey($bundleId)->update([
            'status' => ExpenseBundleStatusEnum::ACTIVE->value,
            'finalized_at' => now(),
        ]);

        $this->postJson('/api/groups/'.$group->id.'/expenses', [
            'title' => 'Late bundled expense',
            'planned_amount' => '20.00',
            'split_type' => SplitTypeEnum::EQUAL->value,
            'bundle_id' => $bundleId,
            'participants' => [$owner->id],
        ])
            ->assertConflict()
            ->assertJsonPath('code', 'expense_bundle.not_editable');

        $this->assertDatabaseMissing('expenses', ['title' => 'Late bundled expense']);
        $this->assertDatabaseMissing('expense_bundle_items', ['bundle_id' => $bundleId]);
        $this->assertDatabaseHas('expense_bundles', [
            'id' => $bundleId,
            'status' => ExpenseBundleStatusEnum::ACTIVE->value,
        ]);
    }

    /** @return array{User,User,Group} */
    private function groupWithMember(): array
    {
        $owner = User::factory()->create();
        $member = User::factory()->create();
        $group = Group::query()->create([
            'owner_id' => $owner->id,
            'title' => 'Trip',
            'status' => GroupStatusEnum::ACTIVE,
        ]);

        foreach ([$owner, $member] as $user) {
            GroupMember::query()->create([
                'group_id' => $group->id,
                'user_id' => $user->id,
                'role' => $user->is($owner) ? GroupMemberRoleEnum::OWNER : GroupMemberRoleEnum::MEMBER,
                'status' => GroupMemberStatusEnum::ACTIVE,
                'joined_at' => now(),
            ]);
        }

        return [$owner, $member, $group];
    }

    private function finalizedAcceptedExpense(User $owner, User $member, Group $group): int
    {
        Sanctum::actingAs($owner);
        $expenseId = (int) $this->postJson('/api/groups/'.$group->id.'/expenses', [
            'title' => 'Dinner',
            'planned_amount' => '100.00',
            'split_type' => SplitTypeEnum::EQUAL->value,
            'participants' => [$member->id],
        ])->assertCreated()->json('data.id');
        $this->postJson('/api/groups/'.$group->id.'/expenses/'.$expenseId.'/finalize')->assertOk();

        Sanctum::actingAs($member);
        $documentHash = (string) $this->getJson('/api/groups/'.$group->id.'/expenses/'.$expenseId)
            ->assertOk()
            ->json('acceptance_document.content_hash');
        $this->postJson('/api/groups/'.$group->id.'/expenses/'.$expenseId.'/participant-decision', [
            'decision' => 'accept',
            'accepted_obligation_terms' => true,
            'accepted_obligation_document_hash' => $documentHash,
        ])->assertOk();

        return $expenseId;
    }

    private function createBundle(Group $group, string $title): int
    {
        return (int) $this->postJson('/api/groups/'.$group->id.'/expense-bundles', [
            'title' => $title,
        ])->assertCreated()->json('data.id');
    }
}
