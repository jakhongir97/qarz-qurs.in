<?php

declare(strict_types=1);

namespace Tests\Feature\Activity;

use App\Domain\ExpenseBundles\Enums\ExpenseBundleStatusEnum;
use App\Domain\ExpenseBundles\Models\ExpenseBundle;
use App\Domain\Groups\Enums\GroupMemberRoleEnum;
use App\Domain\Groups\Enums\GroupMemberStatusEnum;
use App\Domain\Groups\Enums\GroupStatusEnum;
use App\Domain\Groups\Models\Group;
use App\Domain\Groups\Models\GroupMember;
use App\Domain\Obligations\Enums\ObligationSourceTypeEnum;
use App\Domain\Obligations\Enums\ObligationStatusEnum;
use App\Domain\Obligations\Models\Obligation;
use App\Domain\Obligations\Models\ObligationPayment;
use App\Domain\Obligations\Models\ObligationPaymentAllocation;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Shared\Enums\CurrencyCodeEnum;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Users\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

final class ExportActivityCsvTest extends TestCase
{
    use RefreshDatabase;

    public function test_export_requires_authentication(): void
    {
        $this->get('/api/activity/export.csv')->assertUnauthorized();
    }

    public function test_export_contains_only_current_users_activity_and_neutralizes_csv_formulas(): void
    {
        $actor = User::factory()->create(['first_name' => 'Actor', 'last_name' => 'User']);
        $counterparty = User::factory()->create(['first_name' => '=2+2', 'last_name' => null]);
        $stranger = User::factory()->create();
        $pair = $this->createPair($actor, $counterparty);
        $foreignPair = $this->createPair($counterparty, $stranger);
        $visible = $this->createObligation(
            scopeType: ScopeTypeEnum::PAIR,
            scopeId: (int) $pair->id,
            sourceType: ObligationSourceTypeEnum::EXPENSE,
            sourceId: 9_001,
            debtor: $actor,
            creditor: $counterparty,
            amountMinor: 12_345,
        );
        $this->createObligation(
            scopeType: ScopeTypeEnum::PAIR,
            scopeId: (int) $foreignPair->id,
            sourceType: ObligationSourceTypeEnum::EXPENSE,
            sourceId: 9_002,
            debtor: $counterparty,
            creditor: $stranger,
            amountMinor: 99_999,
        );
        $payment = ObligationPayment::query()->create([
            'scope_type' => ScopeTypeEnum::PAIR,
            'scope_id' => (int) $pair->id,
            'payer_id' => (int) $actor->id,
            'amount' => 2_345,
            'paid_at' => now(),
        ]);
        ObligationPaymentAllocation::query()->create([
            'payment_id' => (int) $payment->id,
            'obligation_id' => (int) $visible->id,
            'amount' => 2_345,
        ]);
        Sanctum::actingAs($actor);

        $response = $this->get('/api/activity/export.csv');

        $response->assertOk();
        $this->assertStringStartsWith('text/csv', (string) $response->headers->get('content-type'));
        $this->assertStringContainsString('attachment;', (string) $response->headers->get('content-disposition'));
        $content = $response->streamedContent();
        $this->assertStringNotContainsString((string) $counterparty->phone, $content);
        $rows = $this->csvRows($content);
        $this->assertSame([
            'obligation_id',
            'created_at',
            'direction',
            'counterparty',
            'scope_type',
            'scope_id',
            'scope_title',
            'source_type',
            'source_id',
            'source_title',
            'amount',
            'paid',
            'remaining',
            'currency',
            'status',
            'settled_at',
        ], $rows[0]);
        $this->assertCount(2, $rows);
        $this->assertSame((string) $visible->id, $rows[1][0]);
        $this->assertSame('pay', $rows[1][2]);
        $this->assertSame("'=2+2", $rows[1][3]);
        $this->assertSame('123.45', $rows[1][10]);
        $this->assertSame('23.45', $rows[1][11]);
        $this->assertSame('100.00', $rows[1][12]);
        $this->assertSame('UZS', $rows[1][13]);
    }

    public function test_pair_and_date_filters_are_inclusive_and_foreign_pair_is_hidden(): void
    {
        $actor = User::factory()->create();
        $firstCounterparty = User::factory()->create();
        $secondCounterparty = User::factory()->create();
        $stranger = User::factory()->create();
        $firstPair = $this->createPair($actor, $firstCounterparty);
        $secondPair = $this->createPair($actor, $secondCounterparty);
        $foreignPair = $this->createPair($firstCounterparty, $stranger);
        $included = $this->createObligation(
            scopeType: ScopeTypeEnum::PAIR,
            scopeId: (int) $firstPair->id,
            sourceType: ObligationSourceTypeEnum::DEBT,
            sourceId: 100,
            debtor: $firstCounterparty,
            creditor: $actor,
            amountMinor: 1_000,
            createdAt: '2026-07-15 12:00:00',
        );
        $this->createObligation(
            scopeType: ScopeTypeEnum::PAIR,
            scopeId: (int) $firstPair->id,
            sourceType: ObligationSourceTypeEnum::DEBT,
            sourceId: 101,
            debtor: $actor,
            creditor: $firstCounterparty,
            amountMinor: 2_000,
            createdAt: '2026-07-14 23:59:59',
        );
        $this->createObligation(
            scopeType: ScopeTypeEnum::PAIR,
            scopeId: (int) $secondPair->id,
            sourceType: ObligationSourceTypeEnum::DEBT,
            sourceId: 102,
            debtor: $actor,
            creditor: $secondCounterparty,
            amountMinor: 3_000,
            createdAt: '2026-07-15 12:00:00',
        );
        Sanctum::actingAs($actor);

        $response = $this->get('/api/activity/export.csv?context_type=pair&context_id='.$firstPair->id.'&date_from=2026-07-15&date_to=2026-07-15');

        $response->assertOk();
        $rows = $this->csvRows($response->streamedContent());
        $this->assertCount(2, $rows);
        $this->assertSame((string) $included->id, $rows[1][0]);

        $this->get('/api/activity/export.csv?context_type=pair&context_id='.$foreignPair->id)
            ->assertNotFound();
    }

    public function test_group_and_bundle_filters_require_active_membership_and_limit_the_scope(): void
    {
        $actor = User::factory()->create();
        $counterparty = User::factory()->create();
        $stranger = User::factory()->create();
        $group = $this->createGroup($actor, 'Trip');
        $foreignGroup = $this->createGroup($stranger, 'Private group');
        $bundle = ExpenseBundle::query()->create([
            'group_id' => (int) $group->id,
            'creator_id' => (int) $actor->id,
            'title' => '@Summer costs',
            'status' => ExpenseBundleStatusEnum::ACTIVE,
        ]);
        $foreignBundle = ExpenseBundle::query()->create([
            'group_id' => (int) $foreignGroup->id,
            'creator_id' => (int) $stranger->id,
            'title' => 'Private costs',
            'status' => ExpenseBundleStatusEnum::ACTIVE,
        ]);
        $bundleObligation = $this->createObligation(
            scopeType: ScopeTypeEnum::GROUP,
            scopeId: (int) $group->id,
            sourceType: ObligationSourceTypeEnum::EXPENSE_BUNDLE,
            sourceId: (int) $bundle->id,
            debtor: $actor,
            creditor: $counterparty,
            amountMinor: 5_000,
        );
        $groupObligation = $this->createObligation(
            scopeType: ScopeTypeEnum::GROUP,
            scopeId: (int) $group->id,
            sourceType: ObligationSourceTypeEnum::EXPENSE,
            sourceId: 300,
            debtor: $counterparty,
            creditor: $actor,
            amountMinor: 7_000,
        );
        Sanctum::actingAs($actor);

        $groupRows = $this->csvRows(
            $this->get('/api/activity/export.csv?context_type=group&context_id='.$group->id)
                ->assertOk()
                ->streamedContent(),
        );
        $this->assertSameCanonicalizing(
            [(string) $bundleObligation->id, (string) $groupObligation->id],
            array_column(array_slice($groupRows, 1), 0),
        );

        $bundleRows = $this->csvRows(
            $this->get('/api/activity/export.csv?context_type=bundle&context_id='.$bundle->id)
                ->assertOk()
                ->streamedContent(),
        );
        $this->assertCount(2, $bundleRows);
        $this->assertSame((string) $bundleObligation->id, $bundleRows[1][0]);
        $this->assertSame("'@Summer costs", $bundleRows[1][9]);

        $this->get('/api/activity/export.csv?context_type=group&context_id='.$foreignGroup->id)
            ->assertNotFound();
        $this->get('/api/activity/export.csv?context_type=bundle&context_id='.$foreignBundle->id)
            ->assertNotFound();
    }

    private function createPair(User $first, User $second): Pair
    {
        return Pair::query()->create([
            'user_min_id' => min((int) $first->id, (int) $second->id),
            'user_max_id' => max((int) $first->id, (int) $second->id),
        ]);
    }

    private function createGroup(User $owner, string $title): Group
    {
        $group = Group::query()->create([
            'owner_id' => (int) $owner->id,
            'title' => $title,
            'status' => GroupStatusEnum::ACTIVE,
        ]);
        GroupMember::query()->create([
            'group_id' => (int) $group->id,
            'user_id' => (int) $owner->id,
            'role' => GroupMemberRoleEnum::OWNER,
            'status' => GroupMemberStatusEnum::ACTIVE,
            'joined_at' => now(),
        ]);

        return $group;
    }

    private function createObligation(
        ScopeTypeEnum $scopeType,
        int $scopeId,
        ObligationSourceTypeEnum $sourceType,
        int $sourceId,
        User $debtor,
        User $creditor,
        int $amountMinor,
        ?string $createdAt = null,
    ): Obligation {
        $obligation = Obligation::query()->create([
            'scope_type' => $scopeType,
            'scope_id' => $scopeId,
            'source_type' => $sourceType,
            'source_id' => $sourceId,
            'creditor_id' => (int) $creditor->id,
            'debtor_id' => (int) $debtor->id,
            'amount' => $amountMinor,
            'currency_code' => CurrencyCodeEnum::UZS,
            'status' => ObligationStatusEnum::OPEN,
        ]);

        if ($createdAt !== null) {
            $obligation->forceFill([
                'created_at' => $createdAt,
                'updated_at' => $createdAt,
            ])->save();
        }

        return $obligation;
    }

    /**
     * @return list<list<string|null>>
     */
    private function csvRows(string $csv): array
    {
        $stream = fopen('php://temp', 'w+b');
        $this->assertIsResource($stream);
        fwrite($stream, $csv);
        rewind($stream);
        $rows = [];
        while (($row = fgetcsv($stream, null, ',', '"', '')) !== false) {
            $rows[] = $row;
        }
        fclose($stream);

        return $rows;
    }
}
