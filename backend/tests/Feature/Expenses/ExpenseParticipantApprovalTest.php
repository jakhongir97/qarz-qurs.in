<?php

declare(strict_types=1);

namespace Tests\Feature\Expenses;

use App\Domain\Expenses\Enums\ExpenseParticipantStatusEnum;
use App\Domain\Expenses\Enums\ExpenseStatusEnum;
use App\Domain\Groups\Enums\GroupMemberRoleEnum;
use App\Domain\Groups\Enums\GroupMemberStatusEnum;
use App\Domain\Groups\Enums\GroupStatusEnum;
use App\Domain\Groups\Models\Group;
use App\Domain\Groups\Models\GroupMember;
use App\Domain\Obligations\Enums\ObligationSourceTypeEnum;
use App\Domain\Obligations\Models\Obligation;
use App\Domain\Shared\Enums\SplitTypeEnum;
use App\Domain\Users\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

final class ExpenseParticipantApprovalTest extends TestCase
{
    use RefreshDatabase;

    public function test_group_expense_only_creates_obligations_for_accepted_participants(): void
    {
        $ali = User::factory()->create();
        $vali = User::factory()->create();
        $shali = User::factory()->create();
        $dali = User::factory()->create();
        $group = $this->makeGroup($ali, [$vali, $shali, $dali]);

        Sanctum::actingAs($ali);

        $createResponse = $this->postJson('/api/groups/'.$group->id.'/expenses', [
            'title' => 'Dinner',
            'planned_amount' => '120.00',
            'due_date' => now()->addDays(10)->toDateString(),
            'split_type' => SplitTypeEnum::EQUAL->value,
            'participants' => [$vali->id, $shali->id, $dali->id],
        ]);

        $createResponse->assertCreated();
        $expenseId = (int) $createResponse->json('data.id');

        $this->postJson('/api/groups/'.$group->id.'/expenses/'.$expenseId.'/finalize')
            ->assertOk()
            ->assertJsonPath('status', ExpenseStatusEnum::APPROVAL_PENDING->value)
            ->assertJsonPath('obligations.created_count', 0);

        $this->assertSame(0, Obligation::query()->count());

        Sanctum::actingAs($vali);
        $acceptedHash = $this->expenseAcceptanceHash($group, $expenseId, 'current');
        $this->postJson('/api/groups/'.$group->id.'/expenses/'.$expenseId.'/participant-decision', [
            'decision' => 'accept',
            'accepted_obligation_terms' => true,
            'accepted_obligation_document_hash' => $acceptedHash,
        ])
            ->assertOk()
            ->assertJsonPath('data.status', ExpenseStatusEnum::PARTIALLY_ACCEPTED->value)
            ->assertJsonPath('data.participant_status', ExpenseParticipantStatusEnum::ACCEPTED->value)
            ->assertJsonPath('data.obligations.created_count', 1)
            ->assertJsonPath('data.acceptance_snapshot.document_hash', $acceptedHash);

        $this->assertDatabaseHas('obligation_acceptance_snapshots', [
            'source_type' => ObligationSourceTypeEnum::EXPENSE->value,
            'source_id' => $expenseId,
            'participant_user_id' => $vali->id,
            'document_hash' => $acceptedHash,
        ]);

        $this->assertDatabaseHas('obligations', [
            'scope_id' => $group->id,
            'source_type' => ObligationSourceTypeEnum::EXPENSE->value,
            'source_id' => $expenseId,
            'creditor_id' => $ali->id,
            'debtor_id' => $vali->id,
            'amount' => 3000,
        ]);

        Sanctum::actingAs($shali);
        $this->postJson('/api/groups/'.$group->id.'/expenses/'.$expenseId.'/participant-decision', [
            'decision' => 'reject',
        ])
            ->assertOk()
            ->assertJsonPath('data.status', ExpenseStatusEnum::PARTIALLY_ACCEPTED->value);

        Sanctum::actingAs($dali);
        $this->postJson('/api/groups/'.$group->id.'/expenses/'.$expenseId.'/participant-decision', [
            'decision' => 'reject',
        ])
            ->assertOk()
            ->assertJsonPath('data.status', ExpenseStatusEnum::PARTIALLY_ACCEPTED->value);

        $this->assertDatabaseHas('expenses', [
            'id' => $expenseId,
            'status' => ExpenseStatusEnum::PARTIALLY_ACCEPTED->value,
        ]);
        $this->assertDatabaseHas('expense_participants', [
            'expense_id' => $expenseId,
            'user_id' => $vali->id,
            'status' => ExpenseParticipantStatusEnum::ACCEPTED->value,
        ]);
        $this->assertDatabaseHas('expense_participants', [
            'expense_id' => $expenseId,
            'user_id' => $shali->id,
            'status' => ExpenseParticipantStatusEnum::REJECTED->value,
        ]);
        $this->assertDatabaseHas('expense_participants', [
            'expense_id' => $expenseId,
            'user_id' => $dali->id,
            'status' => ExpenseParticipantStatusEnum::REJECTED->value,
        ]);

        $this->assertSame(1, Obligation::query()->count());
        $this->assertDatabaseMissing('obligations', [
            'source_type' => ObligationSourceTypeEnum::EXPENSE->value,
            'source_id' => $expenseId,
            'debtor_id' => $shali->id,
        ]);
        $this->assertDatabaseMissing('obligations', [
            'source_type' => ObligationSourceTypeEnum::EXPENSE->value,
            'source_id' => $expenseId,
            'debtor_id' => $dali->id,
        ]);
    }

    public function test_group_expense_uses_paid_by_user_as_creditor_instead_of_creator(): void
    {
        $ali = User::factory()->create();
        $vali = User::factory()->create();
        $shali = User::factory()->create();
        $dali = User::factory()->create();
        $group = $this->makeGroup($ali, [$vali, $shali, $dali]);

        Sanctum::actingAs($ali);

        $createResponse = $this->postJson('/api/groups/'.$group->id.'/expenses', [
            'title' => 'Taxi for guests',
            'planned_amount' => '60.00',
            'paid_by_user_id' => $vali->id,
            'due_date' => now()->addDays(10)->toDateString(),
            'split_type' => SplitTypeEnum::EQUAL->value,
            'participants' => [$shali->id, $dali->id],
        ]);

        $createResponse->assertCreated()
            ->assertJsonPath('data.creator_id', $ali->id)
            ->assertJsonPath('data.paid_by_user_id', $vali->id);

        $expenseId = (int) $createResponse->json('data.id');

        $this->postJson('/api/groups/'.$group->id.'/expenses/'.$expenseId.'/finalize')
            ->assertOk()
            ->assertJsonPath('status', ExpenseStatusEnum::APPROVAL_PENDING->value)
            ->assertJsonPath('paid_by_user_id', $vali->id)
            ->assertJsonPath('obligations.created_count', 0);

        Sanctum::actingAs($shali);
        $acceptedHash = $this->expenseAcceptanceHash($group, $expenseId, 'current');
        $this->postJson('/api/groups/'.$group->id.'/expenses/'.$expenseId.'/participant-decision', [
            'decision' => 'accept',
            'accepted_obligation_terms' => true,
            'accepted_obligation_document_hash' => $acceptedHash,
        ])->assertOk()
            ->assertJsonPath('data.status', ExpenseStatusEnum::PARTIALLY_ACCEPTED->value)
            ->assertJsonPath('data.obligations.creditor_id', $vali->id);

        $this->assertDatabaseHas('obligations', [
            'scope_id' => $group->id,
            'source_type' => ObligationSourceTypeEnum::EXPENSE->value,
            'source_id' => $expenseId,
            'creditor_id' => $vali->id,
            'debtor_id' => $shali->id,
            'amount' => 3000,
        ]);

        $this->assertDatabaseMissing('obligations', [
            'scope_id' => $group->id,
            'source_type' => ObligationSourceTypeEnum::EXPENSE->value,
            'source_id' => $expenseId,
            'creditor_id' => $ali->id,
        ]);
    }

    public function test_group_expense_rejects_disabled_legal_evidence_mode(): void
    {
        $ali = User::factory()->create();
        $vali = User::factory()->create();
        $group = $this->makeGroup($ali, [$vali]);

        Sanctum::actingAs($ali);

        $this->postJson('/api/groups/'.$group->id.'/expenses', [
            'title' => 'Dinner',
            'planned_amount' => '120.00',
            'due_date' => now()->addDays(10)->toDateString(),
            'split_type' => SplitTypeEnum::EQUAL->value,
            'legalization_requested' => false,
            'participants' => [$vali->id],
        ])
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['legalization_requested']);
    }

    public function test_group_expense_allows_missing_due_date(): void
    {
        $ali = User::factory()->create();
        $vali = User::factory()->create();
        $group = $this->makeGroup($ali, [$vali]);

        Sanctum::actingAs($ali);

        $response = $this->postJson('/api/groups/'.$group->id.'/expenses', [
            'title' => 'Dinner',
            'planned_amount' => '120.00',
            'split_type' => SplitTypeEnum::EQUAL->value,
            'participants' => [$vali->id],
        ]);

        $response->assertCreated()
            ->assertJsonPath('data.due_date', null);

        $this->assertDatabaseHas('expenses', [
            'id' => (int) $response->json('data.id'),
            'due_date' => null,
        ]);
    }

    /**
     * @param  User[]  $members
     */
    private function makeGroup(User $owner, array $members): Group
    {
        /** @var Group $group */
        $group = Group::query()->create([
            'owner_id' => $owner->id,
            'title' => 'Trip',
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

    private function expenseAcceptanceHash(Group $group, int $expenseId, string $expectedBucket): string
    {
        return (string) $this->getJson('/api/groups/'.$group->id.'/expenses/'.$expenseId)
            ->assertOk()
            ->assertJsonPath('acceptance_document.document_type', 'obligation_acceptance')
            ->assertJsonPath('acceptance_document.source_type', ObligationSourceTypeEnum::EXPENSE->value)
            ->assertJsonPath('acceptance_document.overdue.bucket', $expectedBucket)
            ->json('acceptance_document.content_hash');
    }
}
