<?php

declare(strict_types=1);

namespace Tests\Feature\BorrowRequests;

use App\Domain\BorrowRequests\Enums\BorrowRequestDisbursementMethodEnum;
use App\Domain\BorrowRequests\Enums\BorrowRequestDisbursementStatusEnum;
use App\Domain\BorrowRequests\Enums\BorrowRequestStatusEnum;
use App\Domain\Obligations\Enums\ObligationSourceTypeEnum;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Shared\Support\Money;
use App\Domain\Users\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Schedule;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

final class PairBorrowRequestFlowTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();

        config()->set('obligations.netting.pair_same_currency_enabled', false);
    }

    public function test_it_creates_an_obligation_only_after_cash_receipt_confirmation(): void
    {
        [$borrower, $lender, $pair] = $this->makePair();

        Sanctum::actingAs($borrower);

        $createResponse = $this->postJson('/api/pairs/' . $pair->id . '/borrow-requests', [
            'title' => 'Need short-term help',
            'amount' => '125.50',
            'note' => 'Will return next week',
            'currency_code' => 'UZS',
        ]);

        $createResponse->assertCreated()
            ->assertJsonPath('data.status', BorrowRequestStatusEnum::PENDING->value);

        $borrowRequestId = (int) $createResponse->json('data.id');

        $this->assertDatabaseHas('borrow_requests', [
            'id' => $borrowRequestId,
            'borrower_id' => $borrower->id,
            'lender_id' => $lender->id,
            'status' => BorrowRequestStatusEnum::PENDING->value,
        ]);

        $this->assertDatabaseCount('obligations', 0);

        Sanctum::actingAs($lender);

        $this->postJson('/api/pairs/' . $pair->id . '/borrow-requests/' . $borrowRequestId . '/decision', [
            'decision' => 'accept',
        ])->assertOk()
            ->assertJsonPath('data.status', BorrowRequestStatusEnum::APPROVED_AWAITING_DISBURSEMENT->value);

        $this->assertDatabaseHas('borrow_requests', [
            'id' => $borrowRequestId,
            'status' => BorrowRequestStatusEnum::APPROVED_AWAITING_DISBURSEMENT->value,
        ]);

        $this->assertDatabaseCount('obligations', 0);

        $this->postJson('/api/pairs/' . $pair->id . '/borrow-requests/' . $borrowRequestId . '/disbursements', [
            'method' => BorrowRequestDisbursementMethodEnum::CASH->value,
        ])->assertOk()
            ->assertJsonPath('data.status', BorrowRequestStatusEnum::DISBURSEMENT_IN_PROGRESS->value);

        $this->postJson('/api/pairs/' . $pair->id . '/borrow-requests/' . $borrowRequestId . '/cash/handover')
            ->assertOk();

        Sanctum::actingAs($borrower);

        $receiptResponse = $this->postJson('/api/pairs/' . $pair->id . '/borrow-requests/' . $borrowRequestId . '/cash/receipt');

        $receiptResponse->assertOk()
            ->assertJsonPath('data.status', BorrowRequestStatusEnum::FUNDED->value)
            ->assertJsonPath('data.obligation.creditor_id', $lender->id)
            ->assertJsonPath('data.obligation.debtor_id', $borrower->id)
            ->assertJsonPath('data.obligation.amount', '125.50');

        $this->assertDatabaseHas('borrow_request_disbursements', [
            'borrow_request_id' => $borrowRequestId,
            'method' => BorrowRequestDisbursementMethodEnum::CASH->value,
            'status' => BorrowRequestDisbursementStatusEnum::SUCCEEDED->value,
            'received_by_user_id' => $borrower->id,
        ]);

        $this->assertDatabaseHas('obligations', [
            'scope_id' => $pair->id,
            'source_type' => ObligationSourceTypeEnum::BORROW_REQUEST->value,
            'source_id' => $borrowRequestId,
            'creditor_id' => $lender->id,
            'debtor_id' => $borrower->id,
            'amount' => Money::toMinor('125.50'),
        ]);
    }

    public function test_it_marks_the_request_as_rejected_without_creating_an_obligation(): void
    {
        [$borrower, $lender, $pair] = $this->makePair();

        Sanctum::actingAs($borrower);

        $borrowRequestId = (int) $this->postJson('/api/pairs/' . $pair->id . '/borrow-requests', [
            'title' => 'Need cash now',
            'amount' => '40.00',
        ])->json('data.id');

        Sanctum::actingAs($lender);

        $this->postJson('/api/pairs/' . $pair->id . '/borrow-requests/' . $borrowRequestId . '/decision', [
            'decision' => 'reject',
        ])->assertOk()
            ->assertJsonPath('data.status', BorrowRequestStatusEnum::REJECTED->value);

        $this->assertDatabaseHas('borrow_requests', [
            'id' => $borrowRequestId,
            'status' => BorrowRequestStatusEnum::REJECTED->value,
        ]);

        $this->assertDatabaseCount('obligations', 0);
    }

    public function test_lender_can_cancel_cash_disbursement_before_handover_and_retry(): void
    {
        [$borrower, $lender, $pair] = $this->makePair();

        $borrowRequestId = $this->createApprovedBorrowRequest($pair, $borrower, $lender);

        Sanctum::actingAs($lender);

        $this->postJson('/api/pairs/' . $pair->id . '/borrow-requests/' . $borrowRequestId . '/disbursements', [
            'method' => BorrowRequestDisbursementMethodEnum::CASH->value,
        ])->assertOk()
            ->assertJsonPath('data.status', BorrowRequestStatusEnum::DISBURSEMENT_IN_PROGRESS->value);

        $this->postJson('/api/pairs/' . $pair->id . '/borrow-requests/' . $borrowRequestId . '/disbursements/cancel', [
            'reason' => 'Could not meet today',
        ])->assertOk()
            ->assertJsonPath('data.status', BorrowRequestStatusEnum::APPROVED_AWAITING_DISBURSEMENT->value)
            ->assertJsonPath('data.latest_disbursement.status', BorrowRequestDisbursementStatusEnum::CANCELLED->value)
            ->assertJsonPath('data.latest_disbursement.failure_reason', 'Could not meet today');

        $this->assertDatabaseHas('borrow_request_disbursements', [
            'borrow_request_id' => $borrowRequestId,
            'status' => BorrowRequestDisbursementStatusEnum::CANCELLED->value,
            'failure_reason' => 'Could not meet today',
        ]);
        $this->assertDatabaseCount('obligations', 0);

        $this->postJson('/api/pairs/' . $pair->id . '/borrow-requests/' . $borrowRequestId . '/disbursements', [
            'method' => BorrowRequestDisbursementMethodEnum::CASH->value,
        ])->assertOk()
            ->assertJsonPath('data.status', BorrowRequestStatusEnum::DISBURSEMENT_IN_PROGRESS->value)
            ->assertJsonPath('data.latest_disbursement.status', BorrowRequestDisbursementStatusEnum::STARTED->value);

        $this->assertDatabaseCount('borrow_request_disbursements', 2);
    }

    public function test_borrower_can_dispute_cash_after_handover_without_creating_obligation(): void
    {
        [$borrower, $lender, $pair] = $this->makePair();

        $borrowRequestId = $this->createApprovedBorrowRequest($pair, $borrower, $lender);

        Sanctum::actingAs($lender);

        $this->postJson('/api/pairs/' . $pair->id . '/borrow-requests/' . $borrowRequestId . '/disbursements', [
            'method' => BorrowRequestDisbursementMethodEnum::CASH->value,
        ])->assertOk();

        $this->postJson('/api/pairs/' . $pair->id . '/borrow-requests/' . $borrowRequestId . '/cash/handover')
            ->assertOk();

        $this->postJson('/api/pairs/' . $pair->id . '/borrow-requests/' . $borrowRequestId . '/disbursements/cancel')
            ->assertConflict();

        Sanctum::actingAs($borrower);

        $this->postJson('/api/pairs/' . $pair->id . '/borrow-requests/' . $borrowRequestId . '/cash/dispute', [
            'reason' => 'I did not receive it',
        ])->assertOk()
            ->assertJsonPath('data.status', BorrowRequestStatusEnum::DISPUTED->value)
            ->assertJsonPath('data.latest_disbursement.status', BorrowRequestDisbursementStatusEnum::DISPUTED->value)
            ->assertJsonPath('data.latest_disbursement.failure_reason', 'I did not receive it')
            ->assertJsonPath('data.obligation', null);

        $this->assertDatabaseHas('borrow_requests', [
            'id' => $borrowRequestId,
            'status' => BorrowRequestStatusEnum::DISPUTED->value,
        ]);
        $this->assertDatabaseHas('borrow_request_disbursements', [
            'borrow_request_id' => $borrowRequestId,
            'status' => BorrowRequestDisbursementStatusEnum::DISPUTED->value,
            'failure_reason' => 'I did not receive it',
        ]);
        $this->assertDatabaseCount('obligations', 0);

        $this->postJson('/api/pairs/' . $pair->id . '/borrow-requests/' . $borrowRequestId . '/cash/receipt')
            ->assertConflict();
    }

    public function test_stale_cash_handover_times_out_to_disputed_without_creating_obligation(): void
    {
        [$borrower, $lender, $pair] = $this->makePair();

        $borrowRequestId = $this->createApprovedBorrowRequest($pair, $borrower, $lender);

        Sanctum::actingAs($lender);

        $this->postJson('/api/pairs/' . $pair->id . '/borrow-requests/' . $borrowRequestId . '/disbursements', [
            'method' => BorrowRequestDisbursementMethodEnum::CASH->value,
        ])->assertOk();

        $this->postJson('/api/pairs/' . $pair->id . '/borrow-requests/' . $borrowRequestId . '/cash/handover')
            ->assertOk();

        $this->assertDatabaseHas('borrow_request_disbursements', [
            'borrow_request_id' => $borrowRequestId,
            'status' => BorrowRequestDisbursementStatusEnum::CASH_HANDED_OVER->value,
        ]);

        \DB::table('borrow_request_disbursements')
            ->where('borrow_request_id', $borrowRequestId)
            ->update(['handed_over_at' => now()->subHours(25)]);

        $this->artisan('borrow-requests:expire-stale-cash-handovers --hours=24')
            ->assertExitCode(0);

        $this->assertDatabaseHas('borrow_requests', [
            'id' => $borrowRequestId,
            'status' => BorrowRequestStatusEnum::DISPUTED->value,
        ]);
        $this->assertDatabaseHas('borrow_request_disbursements', [
            'borrow_request_id' => $borrowRequestId,
            'status' => BorrowRequestDisbursementStatusEnum::DISPUTED->value,
            'failure_reason' => 'Cash receipt confirmation timed out after 24 hours.',
        ]);
        $this->assertDatabaseHas('borrow_request_events', [
            'borrow_request_id' => $borrowRequestId,
            'type' => 'borrow_request.cash_receipt_timed_out',
        ]);
        $this->assertDatabaseCount('obligations', 0);
    }

    public function test_stale_cash_handover_cleanup_is_scheduled_without_overlap(): void
    {
        $event = collect(Schedule::events())->first(
            static fn ($event): bool => str_contains(
                (string) $event->command,
                'borrow-requests:expire-stale-cash-handovers'
            )
        );

        $this->assertNotNull($event);
        $this->assertSame('*/15 * * * *', $event->expression);
        $this->assertTrue($event->withoutOverlapping);
    }

    /**
     * @return array{0:User,1:User,2:Pair}
     */
    private function makePair(): array
    {
        $borrower = User::factory()->create();
        $lender = User::factory()->create();

        $pair = Pair::query()->create([
            'user_min_id' => min($borrower->id, $lender->id),
            'user_max_id' => max($borrower->id, $lender->id),
        ]);

        return [$borrower, $lender, $pair];
    }

    private function createApprovedBorrowRequest(Pair $pair, User $borrower, User $lender): int
    {
        Sanctum::actingAs($borrower);

        $borrowRequestId = (int) $this->postJson('/api/pairs/' . $pair->id . '/borrow-requests', [
            'title' => 'Need short-term help',
            'amount' => '125.50',
            'currency_code' => 'UZS',
        ])->assertCreated()
            ->json('data.id');

        Sanctum::actingAs($lender);

        $this->postJson('/api/pairs/' . $pair->id . '/borrow-requests/' . $borrowRequestId . '/decision', [
            'decision' => 'accept',
        ])->assertOk()
            ->assertJsonPath('data.status', BorrowRequestStatusEnum::APPROVED_AWAITING_DISBURSEMENT->value);

        return $borrowRequestId;
    }
}
