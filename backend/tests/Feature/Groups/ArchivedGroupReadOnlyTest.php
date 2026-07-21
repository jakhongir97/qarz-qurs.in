<?php

declare(strict_types=1);

namespace Tests\Feature\Groups;

use App\Domain\Debts\Enums\DebtModeEnum;
use App\Domain\Debts\Enums\DebtStatusEnum;
use App\Domain\Debts\Models\Debt;
use App\Domain\Expenses\Enums\ExpenseStatusEnum;
use App\Domain\Expenses\Models\Expense;
use App\Domain\Groups\Enums\GroupMemberRoleEnum;
use App\Domain\Groups\Enums\GroupMemberStatusEnum;
use App\Domain\Groups\Enums\GroupStatusEnum;
use App\Domain\Groups\Models\Group;
use App\Domain\Groups\Models\GroupMember;
use App\Domain\Obligations\Enums\ObligationSourceTypeEnum;
use App\Domain\Obligations\Enums\ObligationStatusEnum;
use App\Domain\Obligations\Models\Obligation;
use App\Domain\Payments\Enums\CashPaymentRequestStatusEnum;
use App\Domain\Payments\Models\CashPaymentRequest;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Enums\SplitTypeEnum;
use App\Domain\Users\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

final class ArchivedGroupReadOnlyTest extends TestCase
{
    use RefreshDatabase;

    public function test_archived_group_is_hidden_from_active_list_but_still_readable(): void
    {
        [$owner, $group] = $this->makeArchivedGroup();
        Sanctum::actingAs($owner);

        $this->getJson('/api/groups')
            ->assertOk()
            ->assertJsonCount(0, 'data');

        $this->getJson('/api/groups/'.$group->id)->assertOk();
    }

    public function test_archived_group_rejects_new_financial_records_and_members(): void
    {
        [$owner, $group] = $this->makeArchivedGroup();
        Sanctum::actingAs($owner);

        foreach ([
            '/api/groups/'.$group->id.'/leave',
            '/api/groups/'.$group->id.'/members',
            '/api/groups/'.$group->id.'/debts',
            '/api/groups/'.$group->id.'/expenses',
            '/api/groups/'.$group->id.'/expense-bundles',
        ] as $uri) {
            $this->postJson($uri, [])
                ->assertConflict()
                ->assertJsonPath('code', 'group.archived_read_only');
        }
    }

    public function test_archived_group_rejects_all_remaining_financial_mutations(): void
    {
        [$owner, $group] = $this->makeArchivedGroup();
        $debt = Debt::query()->create([
            'scope_type' => ScopeTypeEnum::GROUP,
            'scope_id' => $group->id,
            'creator_id' => $owner->id,
            'borrower_id' => $owner->id,
            'mode' => DebtModeEnum::REPAY_EXACT,
            'currency_code' => 'UZS',
            'title' => 'Archived debt',
            'split_type' => SplitTypeEnum::EQUAL,
            'status' => DebtStatusEnum::DRAFT,
        ]);
        $expense = Expense::query()->create([
            'scope_type' => ScopeTypeEnum::GROUP,
            'scope_id' => $group->id,
            'creator_id' => $owner->id,
            'paid_by_user_id' => $owner->id,
            'title' => 'Archived expense',
            'currency_code' => 'UZS',
            'planned_amount' => 10_000,
            'status' => ExpenseStatusEnum::DRAFT,
            'split_type' => SplitTypeEnum::EQUAL,
            'total_paid' => 0,
        ]);
        Sanctum::actingAs($owner);

        foreach ([
            ['/api/groups/'.$group->id.'/debts/'.$debt->id.'/participant-decision', []],
            ['/api/groups/'.$group->id.'/expenses/'.$expense->id.'/participant-decision', []],
            ['/api/groups/'.$group->id.'/expenses/'.$expense->id.'/close', []],
            ['/api/groups/'.$group->id.'/pay', []],
            ['/api/pay', ['scope_type' => 'group', 'scope_id' => $group->id]],
        ] as [$uri, $payload]) {
            $this->postJson($uri, $payload)
                ->assertConflict()
                ->assertJsonPath('code', 'group.archived_read_only');
        }

        $this->postJson('/api/pay', [
            'scope_type' => 'pair',
            'scope_id' => $group->id,
        ])->assertUnprocessable()
            ->assertJsonValidationErrors(['payment_method']);
    }

    public function test_group_with_open_obligation_cannot_be_archived(): void
    {
        [$owner, $member, $group] = $this->makeActiveGroup();
        Obligation::query()->create([
            'scope_type' => ScopeTypeEnum::GROUP,
            'scope_id' => $group->id,
            'source_type' => ObligationSourceTypeEnum::DEBT,
            'source_id' => 1,
            'creditor_id' => $owner->id,
            'debtor_id' => $member->id,
            'amount' => 10_000,
            'currency_code' => 'UZS',
            'status' => ObligationStatusEnum::OPEN,
        ]);
        Sanctum::actingAs($owner);

        $this->postJson('/api/groups/'.$group->id.'/archive')
            ->assertConflict()
            ->assertJsonPath('code', 'group.archive_has_open_obligations');

        $this->assertSame(GroupStatusEnum::ACTIVE, $group->fresh()->status);
    }

    public function test_group_with_pending_expense_approval_cannot_be_archived(): void
    {
        [$owner, , $group] = $this->makeActiveGroup();
        Expense::query()->create([
            'scope_type' => ScopeTypeEnum::GROUP,
            'scope_id' => $group->id,
            'creator_id' => $owner->id,
            'paid_by_user_id' => $owner->id,
            'title' => 'Pending expense',
            'currency_code' => 'UZS',
            'planned_amount' => 10_000,
            'status' => ExpenseStatusEnum::APPROVAL_PENDING,
            'split_type' => SplitTypeEnum::EQUAL,
            'total_paid' => 10_000,
        ]);
        Sanctum::actingAs($owner);

        $this->postJson('/api/groups/'.$group->id.'/archive')
            ->assertConflict()
            ->assertJsonPath('code', 'group.archive_has_pending_financial_approvals');
    }

    public function test_group_with_pending_debt_approval_cannot_be_archived(): void
    {
        [$owner, , $group] = $this->makeActiveGroup();
        Debt::query()->create([
            'scope_type' => ScopeTypeEnum::GROUP,
            'scope_id' => $group->id,
            'creator_id' => $owner->id,
            'borrower_id' => $owner->id,
            'mode' => DebtModeEnum::REPAY_EXACT,
            'currency_code' => 'UZS',
            'title' => 'Pending debt',
            'split_type' => SplitTypeEnum::EQUAL,
            'status' => DebtStatusEnum::PARTIALLY_ACCEPTED,
        ]);
        Sanctum::actingAs($owner);

        $this->postJson('/api/groups/'.$group->id.'/archive')
            ->assertConflict()
            ->assertJsonPath('code', 'group.archive_has_pending_financial_approvals');
    }

    public function test_active_cash_request_blocks_archive_but_expired_request_does_not(): void
    {
        [$owner, $member, $group] = $this->makeActiveGroup();
        $cashRequest = CashPaymentRequest::query()->create([
            'scope_type' => ScopeTypeEnum::GROUP,
            'scope_id' => $group->id,
            'payer_id' => $owner->id,
            'receiver_id' => $member->id,
            'amount' => 10_000,
            'currency_code' => 'UZS',
            'status' => CashPaymentRequestStatusEnum::PENDING,
            'requested_at' => now(),
            'expires_at' => now()->addHour(),
        ]);
        Sanctum::actingAs($owner);

        $this->postJson('/api/groups/'.$group->id.'/archive')
            ->assertConflict()
            ->assertJsonPath('code', 'group.archive_has_active_cash_payments');

        $cashRequest->update(['expires_at' => now()->subMinute()]);

        $this->postJson('/api/groups/'.$group->id.'/archive')->assertOk();
        $this->assertSame(GroupStatusEnum::ARCHIVED, $group->fresh()->status);

        $this->postJson('/api/groups/'.$group->id.'/archive')
            ->assertConflict()
            ->assertJsonPath('code', 'group.already_archived');
    }

    public function test_archiving_an_archived_group_returns_the_domain_conflict(): void
    {
        [$owner, $group] = $this->makeArchivedGroup();
        Sanctum::actingAs($owner);

        $this->postJson('/api/groups/'.$group->id.'/archive')
            ->assertConflict()
            ->assertJsonPath('code', 'group.already_archived');
    }

    /**
     * @return array{User, Group}
     */
    private function makeArchivedGroup(): array
    {
        $owner = User::factory()->create();
        $group = Group::query()->create([
            'owner_id' => $owner->id,
            'title' => 'Archived group',
            'status' => GroupStatusEnum::ARCHIVED,
        ]);
        GroupMember::query()->create([
            'group_id' => $group->id,
            'user_id' => $owner->id,
            'role' => GroupMemberRoleEnum::OWNER,
            'status' => GroupMemberStatusEnum::ACTIVE,
            'joined_at' => now(),
        ]);

        return [$owner, $group];
    }

    /**
     * @return array{User, User, Group}
     */
    private function makeActiveGroup(): array
    {
        $owner = User::factory()->create();
        $member = User::factory()->create();
        $group = Group::query()->create([
            'owner_id' => $owner->id,
            'title' => 'Active group',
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
}
