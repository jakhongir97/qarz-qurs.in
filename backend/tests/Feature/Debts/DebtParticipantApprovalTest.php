<?php

declare(strict_types=1);

namespace Tests\Feature\Debts;

use App\Domain\Debts\Enums\DebtModeEnum;
use App\Domain\Debts\Enums\DebtParticipantStatusEnum;
use App\Domain\Debts\Enums\DebtStatusEnum;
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

final class DebtParticipantApprovalTest extends TestCase
{
    use RefreshDatabase;

    public function test_group_debt_only_creates_obligations_for_accepted_participants(): void
    {
        $ali = User::factory()->create();
        $vali = User::factory()->create();
        $shali = User::factory()->create();
        $dali = User::factory()->create();
        $group = $this->makeGroup($ali, [$vali, $shali, $dali]);

        Sanctum::actingAs($ali);

        $createResponse = $this->postJson('/api/groups/'.$group->id.'/debts', [
            'title' => 'Cash collection',
            'borrower_id' => $ali->id,
            'mode' => DebtModeEnum::COLLECT_ONLY->value,
            'split_type' => SplitTypeEnum::EQUAL->value,
            'per_member_amount' => '30.00',
            'due_date' => now()->subDays(45)->toDateString(),
            'participants' => [$vali->id, $shali->id, $dali->id],
        ]);

        $createResponse->assertCreated();
        $debtId = (int) $createResponse->json('data.id');

        $this->postJson('/api/groups/'.$group->id.'/debts/'.$debtId.'/finalize')
            ->assertOk()
            ->assertJsonPath('data.status', DebtStatusEnum::APPROVAL_PENDING->value)
            ->assertJsonPath('data.obligations', []);

        $this->assertSame(0, Obligation::query()->count());

        Sanctum::actingAs($vali);
        $acceptedHash = $this->debtAcceptanceHash($group, $debtId);
        $this->postJson('/api/groups/'.$group->id.'/debts/'.$debtId.'/participant-decision', [
            'decision' => 'accept',
            'accepted_obligation_terms' => true,
            'accepted_obligation_document_hash' => $acceptedHash,
        ])
            ->assertOk()
            ->assertJsonPath('data.status', DebtStatusEnum::PARTIALLY_ACCEPTED->value)
            ->assertJsonPath('data.participant_status', DebtParticipantStatusEnum::ACCEPTED->value)
            ->assertJsonPath('data.obligations.created_count', 1)
            ->assertJsonPath('data.acceptance_snapshot.document_hash', $acceptedHash);

        $this->assertDatabaseHas('obligation_acceptance_snapshots', [
            'source_type' => ObligationSourceTypeEnum::DEBT->value,
            'source_id' => $debtId,
            'participant_user_id' => $vali->id,
            'document_hash' => $acceptedHash,
        ]);

        $this->assertDatabaseHas('obligations', [
            'scope_id' => $group->id,
            'source_type' => ObligationSourceTypeEnum::DEBT->value,
            'source_id' => $debtId,
            'creditor_id' => $ali->id,
            'debtor_id' => $vali->id,
            'amount' => 3000,
        ]);

        Sanctum::actingAs($shali);
        $this->postJson('/api/groups/'.$group->id.'/debts/'.$debtId.'/participant-decision', [
            'decision' => 'reject',
        ])
            ->assertOk()
            ->assertJsonPath('data.status', DebtStatusEnum::PARTIALLY_ACCEPTED->value);

        Sanctum::actingAs($dali);
        $this->postJson('/api/groups/'.$group->id.'/debts/'.$debtId.'/participant-decision', [
            'decision' => 'reject',
        ])
            ->assertOk()
            ->assertJsonPath('data.status', DebtStatusEnum::PARTIALLY_ACCEPTED->value);

        $this->assertDatabaseHas('debts', [
            'id' => $debtId,
            'status' => DebtStatusEnum::PARTIALLY_ACCEPTED->value,
        ]);
        $this->assertDatabaseHas('debt_participants', [
            'debt_id' => $debtId,
            'user_id' => $vali->id,
            'status' => DebtParticipantStatusEnum::ACCEPTED->value,
        ]);
        $this->assertDatabaseHas('debt_participants', [
            'debt_id' => $debtId,
            'user_id' => $shali->id,
            'status' => DebtParticipantStatusEnum::REJECTED->value,
        ]);
        $this->assertDatabaseHas('debt_participants', [
            'debt_id' => $debtId,
            'user_id' => $dali->id,
            'status' => DebtParticipantStatusEnum::REJECTED->value,
        ]);

        $this->assertSame(1, Obligation::query()->count());
        $this->assertDatabaseMissing('obligations', [
            'source_type' => ObligationSourceTypeEnum::DEBT->value,
            'source_id' => $debtId,
            'debtor_id' => $shali->id,
        ]);
        $this->assertDatabaseMissing('obligations', [
            'source_type' => ObligationSourceTypeEnum::DEBT->value,
            'source_id' => $debtId,
            'debtor_id' => $dali->id,
        ]);
    }

    public function test_group_debt_rejects_disabled_legal_evidence_mode(): void
    {
        $ali = User::factory()->create();
        $vali = User::factory()->create();
        $group = $this->makeGroup($ali, [$vali]);

        Sanctum::actingAs($ali);

        $this->postJson('/api/groups/'.$group->id.'/debts', [
            'title' => 'Cash collection',
            'borrower_id' => $ali->id,
            'mode' => DebtModeEnum::COLLECT_ONLY->value,
            'split_type' => SplitTypeEnum::EQUAL->value,
            'per_member_amount' => '30.00',
            'due_date' => now()->addDays(10)->toDateString(),
            'legalization_requested' => false,
            'participants' => [$vali->id],
        ])
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['legalization_requested']);
    }

    public function test_group_debt_allows_missing_due_date(): void
    {
        $ali = User::factory()->create();
        $vali = User::factory()->create();
        $group = $this->makeGroup($ali, [$vali]);

        Sanctum::actingAs($ali);

        $response = $this->postJson('/api/groups/'.$group->id.'/debts', [
            'title' => 'Cash collection',
            'borrower_id' => $ali->id,
            'mode' => DebtModeEnum::COLLECT_ONLY->value,
            'split_type' => SplitTypeEnum::EQUAL->value,
            'per_member_amount' => '30.00',
            'participants' => [$vali->id],
        ]);

        $response->assertCreated()
            ->assertJsonPath('data.due_date', null);

        $this->assertDatabaseHas('debts', [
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

    private function debtAcceptanceHash(Group $group, int $debtId): string
    {
        return (string) $this->getJson('/api/groups/'.$group->id.'/debts/'.$debtId)
            ->assertOk()
            ->assertJsonPath('data.acceptance_document.document_type', 'obligation_acceptance')
            ->assertJsonPath('data.acceptance_document.source_type', ObligationSourceTypeEnum::DEBT->value)
            ->assertJsonPath('data.acceptance_document.overdue.bucket', '31_60')
            ->json('data.acceptance_document.content_hash');
    }
}
