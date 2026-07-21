<?php

declare(strict_types=1);

namespace Tests\Feature\Payments;

use App\Domain\Admin\Actions\FeatureFlagResolver;
use App\Domain\Groups\Enums\GroupMemberRoleEnum;
use App\Domain\Groups\Enums\GroupMemberStatusEnum;
use App\Domain\Groups\Enums\GroupStatusEnum;
use App\Domain\Groups\Models\Group;
use App\Domain\Obligations\Actions\ApplyScopeAutoNettingAction;
use App\Domain\Obligations\Enums\ObligationSourceTypeEnum;
use App\Domain\Obligations\Enums\ObligationStatusEnum;
use App\Domain\Obligations\Models\Obligation;
use App\Domain\Obligations\Models\ObligationPayment;
use App\Domain\Obligations\Models\ObligationPaymentAllocation;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Payments\Enums\CashPaymentRequestStatusEnum;
use App\Domain\Payments\Models\CashPaymentRequest;
use App\Domain\Payments\Models\PaymentIdempotency;
use App\Domain\Shared\Enums\CurrencyCodeEnum;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Users\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Artisan;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

final class DirectPayIdempotencyTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();

        config()->set('obligations.netting.pair_same_currency_enabled', false);
        config()->set('obligations.netting.group_same_currency_enabled', false);
        config()->set('payments.cash_requests.expires_minutes', 60);
        app(FeatureFlagResolver::class)->forget('obligations.netting.pair_same_currency_enabled');
        app(FeatureFlagResolver::class)->forget('obligations.netting.group_same_currency_enabled');
    }

    public function test_pair_pay_all_with_idempotency_key_waits_for_cash_receiver_confirmation(): void
    {
        $debtor = User::factory()->create();
        $creditor = User::factory()->create();

        $pair = Pair::query()->create([
            'user_min_id' => min($debtor->id, $creditor->id),
            'user_max_id' => max($debtor->id, $creditor->id),
        ]);

        $firstObligation = $this->createPairObligation($pair, $debtor, $creditor, 300, 1001);
        $secondObligation = $this->createPairObligation($pair, $debtor, $creditor, 700, 1002);

        Sanctum::actingAs($debtor);

        $idempotencyKey = '11111111-1111-4111-8111-111111111111';
        $reviewToken = $this->pairReviewToken($pair, [
            'amount' => '10.00',
            'mode' => 'all',
        ]);

        $firstResponse = $this->postJson('/api/pairs/'.$pair->id.'/pay', [
            'payment_method' => 'cash',
            'amount' => '10.00',
            'mode' => 'all',
            'idempotency_key' => $idempotencyKey,
            'review_token' => $reviewToken,
        ]);

        $firstResponse->assertOk()
            ->assertJsonPath('data.status', 'pending_receiver_confirmation')
            ->assertJsonPath('data.payment_method', 'cash')
            ->assertJsonPath('data.settlement_type', 'manual_cash')
            ->assertJsonPath('data.ledger_status', 'pending_receiver_confirmation')
            ->assertJsonPath('data.money_movement_status', 'waiting_for_cash_receiver_confirmation')
            ->assertJsonPath('data.qarz_qurs_initiated_money_movement', false)
            ->assertJsonPath('data.total_allocated', '10.00')
            ->assertJsonPath('data.cash_payment_requests.0.receiver_id', $creditor->id)
            ->assertJsonPath('data.cash_payment_requests.0.amount', '10.00')
            ->assertJsonCount(2, 'data.allocations')
            ->assertJsonCount(0, 'data.executed')
            ->assertJsonCount(1, 'data.cash_payment_requests');

        $cashPaymentRequestId = (int) $firstResponse->json('data.cash_payment_requests.0.id');
        $originalData = $firstResponse->json('data');

        $this->assertDatabaseHas('cash_payment_requests', [
            'id' => $cashPaymentRequestId,
            'scope_type' => ScopeTypeEnum::PAIR->value,
            'scope_id' => $pair->id,
            'payer_id' => $debtor->id,
            'receiver_id' => $creditor->id,
            'status' => CashPaymentRequestStatusEnum::PENDING->value,
            'amount' => 1000,
            'idempotency_key' => $idempotencyKey,
        ]);
        $this->assertSame(1, CashPaymentRequest::query()->count());
        $this->assertSame(0, ObligationPayment::query()->count());
        $this->assertSame(0, ObligationPaymentAllocation::query()->count());

        /** @var PaymentIdempotency $idempotency */
        $idempotency = PaymentIdempotency::query()->sole();
        $this->assertSame(64, strlen($idempotency->request_fingerprint));
        $this->assertSame(ScopeTypeEnum::PAIR->value, $idempotency->request_payload['scope_type']);
        $this->assertSame($pair->id, $idempotency->request_payload['scope_id']);
        $this->assertSame($debtor->id, $idempotency->request_payload['payer_id']);
        $this->assertSame([$creditor->id], $idempotency->request_payload['receiver_ids']);
        $this->assertSame(1000, $idempotency->request_payload['requested_amount_minor']);
        $this->assertSame('UZS', $idempotency->request_payload['settlement_currency_code']);
        $this->assertSame('all', $idempotency->request_payload['mode']);
        $this->assertSame('cash', $idempotency->request_payload['payment_method']);

        $this->assertDatabaseHas('cash_payment_request_allocations', [
            'cash_payment_request_id' => $cashPaymentRequestId,
            'obligation_id' => $firstObligation->id,
            'amount' => 300,
        ]);
        $this->assertDatabaseHas('cash_payment_request_allocations', [
            'cash_payment_request_id' => $cashPaymentRequestId,
            'obligation_id' => $secondObligation->id,
            'amount' => 700,
        ]);

        $retryResponse = $this->postJson('/api/pairs/'.$pair->id.'/pay', [
            'payment_method' => 'cash',
            'amount' => '10.00',
            'mode' => 'all',
            'idempotency_key' => $idempotencyKey,
            'review_token' => $reviewToken,
        ]);

        $retryResponse->assertOk()
            ->assertJsonPath('data.idempotent_replay', true)
            ->assertJsonPath('data.payment_method', 'cash')
            ->assertJsonPath('data.settlement_type', 'manual_cash')
            ->assertJsonPath('data.ledger_status', 'pending_receiver_confirmation')
            ->assertJsonPath('data.money_movement_status', 'waiting_for_cash_receiver_confirmation')
            ->assertJsonPath('data.qarz_qurs_initiated_money_movement', false)
            ->assertJsonPath('data.total_allocated', '10.00')
            ->assertJsonCount(2, 'data.allocations')
            ->assertJsonCount(0, 'data.executed')
            ->assertJsonCount(1, 'data.cash_payment_requests');

        $this->assertSame($cashPaymentRequestId, (int) $retryResponse->json('data.cash_payment_requests.0.id'));
        $replayedData = $retryResponse->json('data');
        unset($replayedData['idempotent_replay']);
        $this->assertEquals($originalData, $replayedData);
        $this->assertSame(1, CashPaymentRequest::query()->count());
        $this->assertSame(0, ObligationPayment::query()->count());
        $this->assertSame(0, ObligationPaymentAllocation::query()->count());

        $this->postJson('/api/pairs/'.$pair->id.'/pay', [
            'payment_method' => 'cash',
            'amount' => '10.00',
            'mode' => 'all',
            'idempotency_key' => '44444444-4444-4444-8444-444444444444',
            'review_token' => $reviewToken,
        ])->assertConflict()
            ->assertJsonPath('code', 'payment.review_stale');

        $this->assertSame(300, $firstObligation->refresh()->remainingAmount());
        $this->assertSame(700, $secondObligation->refresh()->remainingAmount());
        $this->assertSame(ObligationStatusEnum::OPEN, $firstObligation->status);
        $this->assertSame(ObligationStatusEnum::OPEN, $secondObligation->status);

        Sanctum::actingAs($creditor);

        $confirmResponse = $this->postJson('/api/cash-payment-requests/'.$cashPaymentRequestId.'/confirm');

        $confirmedPaymentId = (int) $confirmResponse->assertOk()
            ->assertJsonPath('data.status', CashPaymentRequestStatusEnum::CONFIRMED->value)
            ->json('data.confirmed_payment_id');

        $this->assertDatabaseHas('cash_payment_requests', [
            'id' => $cashPaymentRequestId,
            'status' => CashPaymentRequestStatusEnum::CONFIRMED->value,
            'confirmed_payment_id' => $confirmedPaymentId,
        ]);
        $this->assertDatabaseHas('obligation_payments', [
            'id' => $confirmedPaymentId,
            'scope_type' => ScopeTypeEnum::PAIR->value,
            'scope_id' => $pair->id,
            'payer_id' => $debtor->id,
            'amount' => 1000,
        ]);
        $this->assertSame(1, ObligationPayment::query()->count());
        $this->assertSame(2, ObligationPaymentAllocation::query()->count());

        $this->assertSame(0, $firstObligation->refresh()->remainingAmount());
        $this->assertSame(0, $secondObligation->refresh()->remainingAmount());
        $this->assertSame(ObligationStatusEnum::SETTLED, $firstObligation->status);
        $this->assertSame(ObligationStatusEnum::SETTLED, $secondObligation->status);

        Sanctum::actingAs($debtor);

        $postConfirmationReplay = $this->postJson('/api/pairs/'.$pair->id.'/pay', [
            'payment_method' => 'cash',
            'amount' => '10.00',
            'mode' => 'all',
            'idempotency_key' => $idempotencyKey,
            'review_token' => $reviewToken,
        ])->assertOk()
            ->assertJsonPath('data.idempotent_replay', true)
            ->assertJsonPath('data.status', 'pending_receiver_confirmation')
            ->assertJsonPath('data.ledger_status', 'pending_receiver_confirmation')
            ->assertJsonPath('data.cash_payment_requests.0.id', $cashPaymentRequestId)
            ->assertJsonPath('data.cash_payment_requests.0.confirmed_payment_id', null);

        $postConfirmationData = $postConfirmationReplay->json('data');
        unset($postConfirmationData['idempotent_replay']);
        $this->assertEquals($originalData, $postConfirmationData);

        $this->assertSame(1, CashPaymentRequest::query()->count());
        $this->assertSame(1, ObligationPayment::query()->count());
        $this->assertSame(2, ObligationPaymentAllocation::query()->count());
    }

    public function test_pair_pay_requires_explicit_cash_payment_method(): void
    {
        $debtor = User::factory()->create();
        $creditor = User::factory()->create();

        $pair = Pair::query()->create([
            'user_min_id' => min($debtor->id, $creditor->id),
            'user_max_id' => max($debtor->id, $creditor->id),
        ]);

        $this->createPairObligation($pair, $debtor, $creditor, 300, 1001);

        Sanctum::actingAs($debtor);

        $this->postJson('/api/pairs/'.$pair->id.'/pay', [
            'amount' => '3.00',
            'mode' => 'all',
            'idempotency_key' => '22222222-2222-4222-8222-222222222222',
        ])->assertUnprocessable()
            ->assertJsonValidationErrors(['payment_method']);

        $this->postJson('/api/pairs/'.$pair->id.'/pay', [
            'payment_method' => 'p2p',
            'amount' => '3.00',
            'mode' => 'all',
            'idempotency_key' => '33333333-3333-4333-8333-333333333333',
        ])->assertUnprocessable()
            ->assertJsonValidationErrors(['payment_method']);

        $this->assertSame(0, ObligationPayment::query()->count());
        $this->assertSame(0, ObligationPaymentAllocation::query()->count());
        $this->assertSame(0, CashPaymentRequest::query()->count());
    }

    public function test_execute_pay_requires_a_uuid_idempotency_key(): void
    {
        $debtor = User::factory()->create();
        $creditor = User::factory()->create();
        $pair = Pair::query()->create([
            'user_min_id' => min($debtor->id, $creditor->id),
            'user_max_id' => max($debtor->id, $creditor->id),
        ]);
        $this->createPairObligation($pair, $debtor, $creditor, 300, 1101);

        Sanctum::actingAs($debtor);

        $payload = [
            'payment_method' => 'cash',
            'amount' => '3.00',
            'mode' => 'all',
        ];

        $this->postJson('/api/pairs/'.$pair->id.'/pay', $payload)
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['idempotency_key']);

        $this->postJson('/api/pairs/'.$pair->id.'/pay', $payload + [
            'idempotency_key' => 'not-a-uuid',
        ])->assertUnprocessable()
            ->assertJsonValidationErrors(['idempotency_key']);

        $this->assertSame(0, PaymentIdempotency::query()->count());
        $this->assertSame(0, CashPaymentRequest::query()->count());
    }

    public function test_idempotency_key_reuse_with_changed_payment_payload_returns_conflict(): void
    {
        $debtor = User::factory()->create();
        $creditor = User::factory()->create();
        $otherCreditor = User::factory()->create();
        $pair = Pair::query()->create([
            'user_min_id' => min($debtor->id, $creditor->id),
            'user_max_id' => max($debtor->id, $creditor->id),
        ]);
        $otherPair = Pair::query()->create([
            'user_min_id' => min($debtor->id, $otherCreditor->id),
            'user_max_id' => max($debtor->id, $otherCreditor->id),
        ]);
        $obligation = $this->createPairObligation($pair, $debtor, $creditor, 500, 1201);
        $this->createPairObligation($otherPair, $debtor, $otherCreditor, 500, 1202);

        Sanctum::actingAs($debtor);
        $key = '77777777-7777-4777-8777-777777777777';
        $target = [
            'source_type' => ObligationSourceTypeEnum::EXPENSE->value,
            'source_id' => $obligation->source_id,
        ];
        $reviewToken = $this->pairReviewToken($pair, [
            'amount' => '3.00',
            'mode' => 'target',
            'target' => $target,
        ]);

        $this->postJson('/api/pairs/'.$pair->id.'/pay', [
            'payment_method' => 'cash',
            'amount' => '3.00',
            'mode' => 'target',
            'target' => $target,
            'idempotency_key' => $key,
            'review_token' => $reviewToken,
        ])->assertOk();

        foreach ([
            [
                'payment_method' => 'cash',
                'amount' => '4.00',
                'mode' => 'target',
                'target' => $target,
                'idempotency_key' => $key,
                'review_token' => $reviewToken,
            ],
            [
                'payment_method' => 'cash',
                'amount' => '3.00',
                'mode' => 'all',
                'idempotency_key' => $key,
                'review_token' => $reviewToken,
            ],
            [
                'payment_method' => 'cash',
                'amount' => '3.00',
                'pay_currency_code' => 'USD',
                'mode' => 'target',
                'target' => $target,
                'idempotency_key' => $key,
                'review_token' => $reviewToken,
            ],
        ] as $changedPayload) {
            $this->postJson('/api/pairs/'.$pair->id.'/pay', $changedPayload)
                ->assertConflict()
                ->assertJsonPath('code', 'payment.idempotency_conflict');
        }

        $this->postJson('/api/pairs/'.$otherPair->id.'/pay', [
            'payment_method' => 'cash',
            'amount' => '3.00',
            'mode' => 'all',
            'idempotency_key' => $key,
            'review_token' => $reviewToken,
        ])->assertConflict()
            ->assertJsonPath('code', 'payment.idempotency_conflict');

        $this->assertSame(1, PaymentIdempotency::query()->count());
        $this->assertSame(1, CashPaymentRequest::query()->count());

        /** @var PaymentIdempotency $idempotency */
        $idempotency = PaymentIdempotency::query()->sole();
        $this->assertSame($target, $idempotency->request_payload['target']);
        $this->assertSame([$creditor->id], $idempotency->request_payload['receiver_ids']);
    }

    public function test_expired_pending_reservation_is_ignored_and_cannot_be_confirmed(): void
    {
        config()->set('payments.cash_requests.expires_minutes', 10);
        $debtor = User::factory()->create();
        $creditor = User::factory()->create();
        $pair = Pair::query()->create([
            'user_min_id' => min($debtor->id, $creditor->id),
            'user_max_id' => max($debtor->id, $creditor->id),
        ]);
        $this->createPairObligation($pair, $debtor, $creditor, 300, 1301);

        Sanctum::actingAs($debtor);
        $firstReviewToken = $this->pairReviewToken($pair, ['amount' => '3.00', 'mode' => 'all']);
        $firstRequestId = (int) $this->postJson('/api/pairs/'.$pair->id.'/pay', [
            'payment_method' => 'cash',
            'amount' => '3.00',
            'mode' => 'all',
            'idempotency_key' => '88888888-8888-4888-8888-888888888888',
            'review_token' => $firstReviewToken,
        ])->assertOk()->json('data.cash_payment_requests.0.id');

        $this->travel(11)->minutes();
        $secondReviewToken = $this->pairReviewToken($pair, ['amount' => '3.00', 'mode' => 'all']);

        $this->postJson('/api/pairs/'.$pair->id.'/pay', [
            'payment_method' => 'cash',
            'amount' => '3.00',
            'mode' => 'all',
            'idempotency_key' => '99999999-9999-4999-8999-999999999999',
            'review_token' => $secondReviewToken,
        ])->assertOk();

        Sanctum::actingAs($creditor);
        $this->postJson('/api/cash-payment-requests/'.$firstRequestId.'/confirm')
            ->assertConflict()
            ->assertJsonPath('code', 'cash_payment.confirm.expired');

        $this->assertDatabaseHas('cash_payment_requests', [
            'id' => $firstRequestId,
            'status' => CashPaymentRequestStatusEnum::EXPIRED->value,
        ]);
        $this->assertSame(0, ObligationPayment::query()->count());
        $this->travelBack();
    }

    public function test_expiry_command_marks_stale_requests_expired_and_releases_reservations(): void
    {
        config()->set('payments.cash_requests.expires_minutes', 5);
        $debtor = User::factory()->create();
        $creditor = User::factory()->create();
        $pair = Pair::query()->create([
            'user_min_id' => min($debtor->id, $creditor->id),
            'user_max_id' => max($debtor->id, $creditor->id),
        ]);
        $this->createPairObligation($pair, $debtor, $creditor, 300, 1401);

        Sanctum::actingAs($debtor);
        $firstReviewToken = $this->pairReviewToken($pair, ['amount' => '3.00', 'mode' => 'all']);
        $requestId = (int) $this->postJson('/api/pairs/'.$pair->id.'/pay', [
            'payment_method' => 'cash',
            'amount' => '3.00',
            'mode' => 'all',
            'idempotency_key' => 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
            'review_token' => $firstReviewToken,
        ])->assertOk()->json('data.cash_payment_requests.0.id');

        $this->travel(6)->minutes();

        $this->assertSame(0, Artisan::call('cash-payments:expire-stale'));
        $this->assertDatabaseHas('cash_payment_requests', [
            'id' => $requestId,
            'status' => CashPaymentRequestStatusEnum::EXPIRED->value,
        ]);

        $secondReviewToken = $this->pairReviewToken($pair, ['amount' => '3.00', 'mode' => 'all']);
        $this->postJson('/api/pairs/'.$pair->id.'/pay', [
            'payment_method' => 'cash',
            'amount' => '3.00',
            'mode' => 'all',
            'idempotency_key' => 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
            'review_token' => $secondReviewToken,
        ])->assertOk();
        $this->travelBack();
    }

    public function test_pair_auto_netting_preserves_active_cash_reservation_until_receiver_confirms(): void
    {
        config()->set('obligations.netting.pair_same_currency_enabled', true);
        $debtor = User::factory()->create();
        $creditor = User::factory()->create();
        $pair = Pair::query()->create([
            'user_min_id' => min($debtor->id, $creditor->id),
            'user_max_id' => max($debtor->id, $creditor->id),
        ]);
        $reserved = $this->createPairObligation($pair, $debtor, $creditor, 300, 1501);
        $reverse = $this->createPairObligation($pair, $creditor, $debtor, 300, 1502);

        Sanctum::actingAs($debtor);
        $reviewToken = $this->pairReviewToken($pair, ['amount' => '3.00', 'mode' => 'all']);
        $requestId = (int) $this->postJson('/api/pairs/'.$pair->id.'/pay', [
            'payment_method' => 'cash',
            'amount' => '3.00',
            'mode' => 'all',
            'idempotency_key' => 'cccccccc-cccc-4ccc-8ccc-cccccccccccc',
            'review_token' => $reviewToken,
        ])->assertOk()->json('data.cash_payment_requests.0.id');

        $result = app(ApplyScopeAutoNettingAction::class)->execute(ScopeTypeEnum::PAIR, (int) $pair->id);

        $this->assertTrue($result['applied']);
        $this->assertSame(0, $result['netted_minor']);
        $this->assertSame(0, ObligationPayment::query()->count());
        $this->assertSame(ObligationStatusEnum::OPEN, $reserved->refresh()->status);
        $this->assertSame(ObligationStatusEnum::OPEN, $reverse->refresh()->status);

        Sanctum::actingAs($creditor);
        $this->postJson('/api/cash-payment-requests/'.$requestId.'/confirm')
            ->assertOk()
            ->assertJsonPath('data.status', CashPaymentRequestStatusEnum::CONFIRMED->value);

        $this->assertSame(ObligationStatusEnum::SETTLED, $reserved->refresh()->status);
        $this->assertSame(ObligationStatusEnum::OPEN, $reverse->refresh()->status);
    }

    public function test_group_auto_netting_preserves_active_cash_reservation_until_receiver_confirms(): void
    {
        config()->set('obligations.netting.group_same_currency_enabled', true);
        $debtor = User::factory()->create();
        $creditor = User::factory()->create();
        $group = Group::query()->create([
            'owner_id' => $debtor->id,
            'title' => 'Reserved group',
            'status' => GroupStatusEnum::ACTIVE,
        ]);
        foreach ([$debtor, $creditor] as $user) {
            $group->members()->create([
                'user_id' => $user->id,
                'role' => $user->is($debtor) ? GroupMemberRoleEnum::OWNER : GroupMemberRoleEnum::MEMBER,
                'status' => GroupMemberStatusEnum::ACTIVE,
                'joined_at' => now(),
            ]);
        }
        $reserved = $this->createGroupObligation($group, $debtor, $creditor, 300, 2501);
        $reverse = $this->createGroupObligation($group, $creditor, $debtor, 300, 2502);

        Sanctum::actingAs($debtor);
        $reviewToken = $this->groupReviewToken($group, ['amount' => '3.00', 'mode' => 'all']);
        $requestId = (int) $this->postJson('/api/groups/'.$group->id.'/pay', [
            'payment_method' => 'cash',
            'amount' => '3.00',
            'mode' => 'all',
            'idempotency_key' => 'dddddddd-dddd-4ddd-8ddd-dddddddddddd',
            'review_token' => $reviewToken,
        ])->assertOk()->json('data.cash_payment_requests.0.id');

        $result = app(ApplyScopeAutoNettingAction::class)->execute(ScopeTypeEnum::GROUP, (int) $group->id);

        $this->assertTrue($result['applied']);
        $this->assertSame(0, $result['netted_minor']);
        $this->assertSame(0, ObligationPayment::query()->count());
        $this->assertSame(ObligationStatusEnum::OPEN, $reserved->refresh()->status);
        $this->assertSame(ObligationStatusEnum::OPEN, $reverse->refresh()->status);

        Sanctum::actingAs($creditor);
        $this->postJson('/api/cash-payment-requests/'.$requestId.'/confirm')
            ->assertOk()
            ->assertJsonPath('data.status', CashPaymentRequestStatusEnum::CONFIRMED->value);

        $this->assertSame(ObligationStatusEnum::SETTLED, $reserved->refresh()->status);
        $this->assertSame(ObligationStatusEnum::OPEN, $reverse->refresh()->status);
    }

    public function test_cash_receiver_can_dispute_pending_cash_payment_without_settling_obligation(): void
    {
        $debtor = User::factory()->create();
        $creditor = User::factory()->create();

        $pair = Pair::query()->create([
            'user_min_id' => min($debtor->id, $creditor->id),
            'user_max_id' => max($debtor->id, $creditor->id),
        ]);

        $obligation = $this->createPairObligation($pair, $debtor, $creditor, 300, 1001);

        Sanctum::actingAs($debtor);
        $reviewToken = $this->pairReviewToken($pair, ['amount' => '3.00', 'mode' => 'all']);

        $cashPaymentRequestId = (int) $this->postJson('/api/pairs/'.$pair->id.'/pay', [
            'payment_method' => 'cash',
            'amount' => '3.00',
            'mode' => 'all',
            'idempotency_key' => '55555555-5555-4555-8555-555555555555',
            'review_token' => $reviewToken,
        ])->assertOk()
            ->json('data.cash_payment_requests.0.id');

        Sanctum::actingAs($creditor);

        $this->postJson('/api/cash-payment-requests/'.$cashPaymentRequestId.'/dispute', [
            'reason' => 'I did not receive cash',
        ])->assertOk()
            ->assertJsonPath('data.status', CashPaymentRequestStatusEnum::DISPUTED->value)
            ->assertJsonPath('data.failure_reason', 'I did not receive cash');

        $this->assertDatabaseHas('cash_payment_requests', [
            'id' => $cashPaymentRequestId,
            'status' => CashPaymentRequestStatusEnum::DISPUTED->value,
            'failure_reason' => 'I did not receive cash',
        ]);
        $this->assertSame(0, ObligationPayment::query()->count());
        $this->assertSame(0, ObligationPaymentAllocation::query()->count());
        $this->assertSame(300, $obligation->refresh()->remainingAmount());
        $this->assertSame(ObligationStatusEnum::OPEN, $obligation->status);
    }

    public function test_group_pay_all_splits_pending_cash_requests_by_receiver(): void
    {
        $debtor = User::factory()->create();
        $firstCreditor = User::factory()->create();
        $secondCreditor = User::factory()->create();

        $group = Group::query()->create([
            'owner_id' => $debtor->id,
            'title' => 'Roommates',
            'status' => GroupStatusEnum::ACTIVE,
        ]);

        foreach ([$debtor, $firstCreditor, $secondCreditor] as $user) {
            $group->members()->create([
                'user_id' => $user->id,
                'role' => $user->is($debtor) ? GroupMemberRoleEnum::OWNER : GroupMemberRoleEnum::MEMBER,
                'status' => GroupMemberStatusEnum::ACTIVE,
                'joined_at' => now(),
            ]);
        }

        $this->createGroupObligation($group, $debtor, $firstCreditor, 300, 2001);
        $this->createGroupObligation($group, $debtor, $secondCreditor, 700, 2002);

        Sanctum::actingAs($debtor);
        $reviewToken = $this->groupReviewToken($group, ['amount' => '10.00', 'mode' => 'all']);

        $response = $this->postJson('/api/groups/'.$group->id.'/pay', [
            'payment_method' => 'cash',
            'amount' => '10.00',
            'mode' => 'all',
            'idempotency_key' => '66666666-6666-4666-8666-666666666666',
            'review_token' => $reviewToken,
        ]);

        $response->assertOk()
            ->assertJsonPath('data.status', 'pending_receiver_confirmation')
            ->assertJsonPath('data.total_allocated', '10.00')
            ->assertJsonCount(2, 'data.cash_payment_requests');

        $this->assertDatabaseHas('cash_payment_requests', [
            'scope_type' => ScopeTypeEnum::GROUP->value,
            'scope_id' => $group->id,
            'payer_id' => $debtor->id,
            'receiver_id' => $firstCreditor->id,
            'amount' => 300,
            'status' => CashPaymentRequestStatusEnum::PENDING->value,
        ]);
        $this->assertDatabaseHas('cash_payment_requests', [
            'scope_type' => ScopeTypeEnum::GROUP->value,
            'scope_id' => $group->id,
            'payer_id' => $debtor->id,
            'receiver_id' => $secondCreditor->id,
            'amount' => 700,
            'status' => CashPaymentRequestStatusEnum::PENDING->value,
        ]);
        $this->assertSame(2, CashPaymentRequest::query()->count());
        $this->assertSame(0, ObligationPayment::query()->count());
    }

    /**
     * @param array<string, mixed> $previewPayload
     */
    private function pairReviewToken(Pair $pair, array $previewPayload): string
    {
        return (string) $this->postJson('/api/pairs/'.$pair->id.'/pay/preview', $previewPayload)
            ->assertOk()
            ->assertJsonStructure(['data' => ['review_token', 'review_expires_at']])
            ->json('data.review_token');
    }

    /**
     * @param array<string, mixed> $previewPayload
     */
    private function groupReviewToken(Group $group, array $previewPayload): string
    {
        return (string) $this->postJson('/api/groups/'.$group->id.'/pay/preview', $previewPayload)
            ->assertOk()
            ->assertJsonStructure(['data' => ['review_token', 'review_expires_at']])
            ->json('data.review_token');
    }

    private function createPairObligation(
        Pair $pair,
        User $debtor,
        User $creditor,
        int $amountMinor,
        int $sourceId,
    ): Obligation {
        /** @var Obligation $obligation */
        $obligation = Obligation::query()->create([
            'scope_type' => ScopeTypeEnum::PAIR,
            'scope_id' => (int) $pair->id,
            'source_type' => ObligationSourceTypeEnum::EXPENSE,
            'source_id' => $sourceId,
            'creditor_id' => (int) $creditor->id,
            'debtor_id' => (int) $debtor->id,
            'amount' => $amountMinor,
            'currency_code' => CurrencyCodeEnum::UZS,
            'status' => ObligationStatusEnum::OPEN,
        ]);

        return $obligation;
    }

    private function createGroupObligation(
        Group $group,
        User $debtor,
        User $creditor,
        int $amountMinor,
        int $sourceId,
    ): Obligation {
        /** @var Obligation $obligation */
        $obligation = Obligation::query()->create([
            'scope_type' => ScopeTypeEnum::GROUP,
            'scope_id' => (int) $group->id,
            'source_type' => ObligationSourceTypeEnum::EXPENSE,
            'source_id' => $sourceId,
            'creditor_id' => (int) $creditor->id,
            'debtor_id' => (int) $debtor->id,
            'amount' => $amountMinor,
            'currency_code' => CurrencyCodeEnum::UZS,
            'status' => ObligationStatusEnum::OPEN,
        ]);

        return $obligation;
    }
}
