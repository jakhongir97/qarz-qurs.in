<?php

declare(strict_types=1);

namespace Tests\Feature\Users;

use App\Domain\BorrowRequests\Enums\BorrowRequestDisbursementMethodEnum;
use App\Domain\BorrowRequests\Enums\BorrowRequestDisbursementStatusEnum;
use App\Domain\BorrowRequests\Enums\BorrowRequestStatusEnum;
use App\Domain\BorrowRequests\Models\BorrowRequest;
use App\Domain\BorrowRequests\Models\BorrowRequestDisbursement;
use App\Domain\Expenses\Enums\ExpenseParticipantStatusEnum;
use App\Domain\Expenses\Enums\ExpenseStatusEnum;
use App\Domain\Expenses\Models\Expense;
use App\Domain\Expenses\Models\ExpenseParticipant;
use App\Domain\Groups\Enums\GroupMemberRoleEnum;
use App\Domain\Groups\Enums\GroupMemberStatusEnum;
use App\Domain\Groups\Enums\GroupStatusEnum;
use App\Domain\Groups\Models\Group;
use App\Domain\Groups\Models\GroupMember;
use App\Domain\Obligations\Enums\ObligationSourceTypeEnum;
use App\Domain\Obligations\Enums\ObligationStatusEnum;
use App\Domain\Obligations\Models\Obligation;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Payments\Enums\CashPaymentRequestStatusEnum;
use App\Domain\Payments\Models\CashPaymentRequest;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Enums\SplitTypeEnum;
use App\Domain\Users\Enums\UserStatusEnum;
use App\Domain\Users\Actions\FinancialExitGuardAction;
use App\Domain\Users\Models\User;
use App\Domain\Users\Models\UserDevice;
use App\Domain\Shared\Exceptions\DomainException;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

final class FinancialExitGuardTest extends TestCase
{
    use RefreshDatabase;

    public function test_user_cannot_leave_group_with_open_obligation(): void
    {
        $owner = User::factory()->create();
        $member = User::factory()->create();
        $group = $this->makeGroup($owner, [$member]);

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

        Sanctum::actingAs($member);

        $this->postJson('/api/groups/' . $group->id . '/leave')
            ->assertStatus(409)
            ->assertJsonPath('code', 'group.leave_has_open_obligations');

        $this->assertDatabaseHas('group_members', [
            'group_id' => $group->id,
            'user_id' => $member->id,
            'status' => GroupMemberStatusEnum::ACTIVE->value,
            'left_at' => null,
        ]);
    }

    public function test_user_cannot_leave_group_with_pending_financial_approval(): void
    {
        $owner = User::factory()->create();
        $member = User::factory()->create();
        $group = $this->makeGroup($owner, [$member]);

        /** @var Expense $expense */
        $expense = Expense::query()->create([
            'scope_type' => ScopeTypeEnum::GROUP,
            'scope_id' => $group->id,
            'creator_id' => $owner->id,
            'paid_by_user_id' => $owner->id,
            'title' => 'Pending dinner',
            'due_date' => now()->addDays(10)->toDateString(),
            'currency_code' => 'UZS',
            'planned_amount' => 10_000,
            'status' => ExpenseStatusEnum::APPROVAL_PENDING,
            'split_type' => SplitTypeEnum::EQUAL,
            'total_paid' => 10_000,
            'finalized_at' => now(),
        ]);

        ExpenseParticipant::query()->create([
            'expense_id' => $expense->id,
            'user_id' => $member->id,
            'share_amount' => 5_000,
            'status' => ExpenseParticipantStatusEnum::PENDING,
        ]);

        Sanctum::actingAs($member);

        $this->postJson('/api/groups/' . $group->id . '/leave')
            ->assertStatus(409)
            ->assertJsonPath('code', 'group.leave_has_pending_financial_approvals');
    }

    public function test_user_cannot_delete_account_with_open_obligation(): void
    {
        $user = User::factory()->create();
        $counterparty = User::factory()->create();
        $pair = Pair::query()->create([
            'user_min_id' => min($user->id, $counterparty->id),
            'user_max_id' => max($user->id, $counterparty->id),
        ]);

        Obligation::query()->create([
            'scope_type' => ScopeTypeEnum::PAIR,
            'scope_id' => $pair->id,
            'source_type' => ObligationSourceTypeEnum::DEBT,
            'source_id' => 1,
            'creditor_id' => $counterparty->id,
            'debtor_id' => $user->id,
            'amount' => 20_000,
            'currency_code' => 'UZS',
            'status' => ObligationStatusEnum::OPEN,
        ]);

        Sanctum::actingAs($user);

        $this->deleteJson('/api/me')
            ->assertStatus(409)
            ->assertJsonPath('code', 'user.delete_has_open_obligations');

        $this->assertNull($user->fresh()->deleted_at);
    }

    public function test_active_pending_cash_payment_prevents_account_deletion(): void
    {
        [$user, $counterparty, $pair] = $this->pairUsers();
        CashPaymentRequest::query()->create([
            'scope_type' => ScopeTypeEnum::PAIR,
            'scope_id' => $pair->id,
            'payer_id' => $user->id,
            'receiver_id' => $counterparty->id,
            'amount' => 10_000,
            'currency_code' => 'UZS',
            'status' => CashPaymentRequestStatusEnum::PENDING,
            'requested_at' => now(),
            'expires_at' => now()->addHour(),
        ]);

        Sanctum::actingAs($user);
        $this->deleteJson('/api/me')
            ->assertConflict()
            ->assertJsonPath('code', 'user.delete_has_pending_financial_approvals');
    }

    public function test_expired_pending_cash_payment_does_not_prevent_account_deletion(): void
    {
        [$user, $counterparty, $pair] = $this->pairUsers();
        CashPaymentRequest::query()->create([
            'scope_type' => ScopeTypeEnum::PAIR,
            'scope_id' => $pair->id,
            'payer_id' => $user->id,
            'receiver_id' => $counterparty->id,
            'amount' => 10_000,
            'currency_code' => 'UZS',
            'status' => CashPaymentRequestStatusEnum::PENDING,
            'requested_at' => now()->subHours(2),
            'expires_at' => now()->subMinute(),
        ]);

        Sanctum::actingAs($user);
        $this->deleteJson('/api/me')->assertNoContent();
        $this->assertSame(UserStatusEnum::DELETED, $user->fresh()->status);
    }

    public function test_every_unresolved_borrow_request_role_prevents_account_deletion(): void
    {
        $unresolvedStatuses = [
            BorrowRequestStatusEnum::PENDING,
            BorrowRequestStatusEnum::APPROVED_AWAITING_DISBURSEMENT,
            BorrowRequestStatusEnum::DISBURSEMENT_IN_PROGRESS,
            BorrowRequestStatusEnum::FAILED_RETRYABLE,
            BorrowRequestStatusEnum::FUNDED,
            BorrowRequestStatusEnum::DISPUTED,
        ];
        $guard = app(FinancialExitGuardAction::class);

        foreach ($unresolvedStatuses as $status) {
            [$borrower, $lender, $pair] = $this->pairUsers();
            $this->createBorrowRequest($pair, $borrower, $lender, $status);

            foreach ([$borrower, $lender] as $user) {
                try {
                    $guard->assertUserCanDeleteAccount((int) $user->id);
                    $this->fail('Unresolved borrow status '.$status->name.' allowed account deletion.');
                } catch (DomainException $exception) {
                    $this->assertSame('user.delete_has_unresolved_borrow_activity', $exception->codeKey());
                }
            }
        }
    }

    public function test_cash_handed_over_disbursement_blocks_deletion_even_if_parent_status_is_terminal(): void
    {
        [$borrower, $lender, $pair] = $this->pairUsers();
        $borrowRequest = $this->createBorrowRequest(
            $pair,
            $borrower,
            $lender,
            BorrowRequestStatusEnum::CANCELLED,
        );

        BorrowRequestDisbursement::query()->create([
            'borrow_request_id' => $borrowRequest->id,
            'method' => BorrowRequestDisbursementMethodEnum::CASH,
            'status' => BorrowRequestDisbursementStatusEnum::CASH_HANDED_OVER,
            'started_by_user_id' => $lender->id,
            'handed_over_by_user_id' => $lender->id,
            'started_at' => now()->subMinute(),
            'handed_over_at' => now(),
        ]);

        Sanctum::actingAs($borrower);
        $this->deleteJson('/api/me')
            ->assertConflict()
            ->assertJsonPath('code', 'user.delete_has_unresolved_borrow_activity');

        $this->assertSame(UserStatusEnum::ACTIVE, $borrower->fresh()->status);
    }

    public function test_every_unresolved_disbursement_status_blocks_both_participants_on_a_terminal_parent(): void
    {
        $guard = app(FinancialExitGuardAction::class);

        foreach ([
            BorrowRequestDisbursementStatusEnum::STARTED,
            BorrowRequestDisbursementStatusEnum::CASH_HANDED_OVER,
            BorrowRequestDisbursementStatusEnum::DISPUTED,
        ] as $status) {
            [$borrower, $lender, $pair] = $this->pairUsers();
            $borrowRequest = $this->createBorrowRequest(
                $pair,
                $borrower,
                $lender,
                BorrowRequestStatusEnum::CANCELLED,
            );

            BorrowRequestDisbursement::query()->create([
                'borrow_request_id' => $borrowRequest->id,
                'method' => BorrowRequestDisbursementMethodEnum::CASH,
                'status' => $status,
                'started_by_user_id' => $lender->id,
                'handed_over_by_user_id' => $status === BorrowRequestDisbursementStatusEnum::STARTED
                    ? null
                    : $lender->id,
                'started_at' => now()->subMinute(),
                'handed_over_at' => $status === BorrowRequestDisbursementStatusEnum::STARTED
                    ? null
                    : now(),
            ]);

            foreach ([$borrower, $lender] as $user) {
                try {
                    $guard->assertUserCanDeleteAccount((int) $user->id);
                    $this->fail('Unresolved disbursement status '.$status->name.' allowed account deletion.');
                } catch (DomainException $exception) {
                    $this->assertSame('user.delete_has_unresolved_borrow_activity', $exception->codeKey());
                }
            }
        }
    }

    public function test_delete_account_closes_and_anonymizes_user_without_soft_deleting_ledger_identity(): void
    {
        $owner = User::factory()->create();
        $user = User::factory()->create([
            'first_name' => 'Vali',
            'last_name' => 'Valiyev',
            'phone' => '998901234567',
        ]);
        $group = $this->makeGroup($owner, [$user]);
        $devices = collect([
            UserDevice::query()->create([
                'user_id' => $user->id,
                'platform' => 'ios',
                'device_token' => 'account-delete-device-1',
                'app_env' => 'production',
                'is_active' => true,
                'last_seen_at' => now()->subDay(),
            ]),
            UserDevice::query()->create([
                'user_id' => $user->id,
                'platform' => 'ios',
                'device_token' => 'account-delete-device-2',
                'app_env' => 'production',
                'is_active' => true,
                'last_seen_at' => now()->subDay(),
            ]),
        ]);

        Sanctum::actingAs($user);

        $this->deleteJson('/api/me')
            ->assertNoContent();

        $closed = $user->fresh();

        $this->assertNotNull($closed);
        $this->assertNull($closed->deleted_at);
        $this->assertSame(UserStatusEnum::DELETED, $closed->status);
        $this->assertNull($closed->first_name);
        $this->assertNull($closed->last_name);
        $this->assertStringStartsWith('deleted_' . $user->id . '_', (string) $closed->phone);
        $devices->each(function (UserDevice $device): void {
            $device->refresh();
            $this->assertFalse($device->is_active);
            $this->assertNotNull($device->last_seen_at);
        });

        $this->assertDatabaseHas('group_members', [
            'group_id' => $group->id,
            'user_id' => $user->id,
            'status' => GroupMemberStatusEnum::LEFT->value,
        ]);
    }

    /**
     * @param User[] $members
     */
    private function makeGroup(User $owner, array $members): Group
    {
        /** @var Group $group */
        $group = Group::query()->create([
            'owner_id' => $owner->id,
            'title' => 'Family',
            'status' => GroupStatusEnum::ACTIVE,
        ]);

        foreach ([$owner, ...$members] as $member) {
            GroupMember::query()->create([
                'group_id' => $group->id,
                'user_id' => $member->id,
                'role' => $member->is($owner) ? GroupMemberRoleEnum::OWNER : GroupMemberRoleEnum::MEMBER,
                'status' => GroupMemberStatusEnum::ACTIVE,
                'joined_at' => now(),
            ]);
        }

        return $group;
    }

    /** @return array{User,User,Pair} */
    private function pairUsers(): array
    {
        $user = User::factory()->create();
        $counterparty = User::factory()->create();
        $pair = Pair::query()->create([
            'user_min_id' => min($user->id, $counterparty->id),
            'user_max_id' => max($user->id, $counterparty->id),
        ]);

        return [$user, $counterparty, $pair];
    }

    private function createBorrowRequest(
        Pair $pair,
        User $borrower,
        User $lender,
        BorrowRequestStatusEnum $status,
    ): BorrowRequest {
        return BorrowRequest::query()->create([
            'pair_id' => $pair->id,
            'creator_id' => $borrower->id,
            'borrower_id' => $borrower->id,
            'lender_id' => $lender->id,
            'title' => 'Unresolved borrow',
            'amount' => '10.00',
            'currency_code' => 'UZS',
            'status' => $status,
        ]);
    }
}
