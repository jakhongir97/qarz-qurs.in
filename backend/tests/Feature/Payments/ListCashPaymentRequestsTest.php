<?php

declare(strict_types=1);

namespace Tests\Feature\Payments;

use App\Domain\Payments\Enums\CashPaymentRequestStatusEnum;
use App\Domain\Payments\Models\CashPaymentRequest;
use App\Domain\Shared\Enums\CurrencyCodeEnum;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Users\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

final class ListCashPaymentRequestsTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();

        config()->set('payments.cash_requests.expires_minutes', 60);
    }

    public function test_endpoint_requires_authentication(): void
    {
        $this->getJson('/api/me/cash-payment-requests')->assertUnauthorized();
    }

    public function test_lists_only_active_pending_requests_where_user_is_payer_or_receiver(): void
    {
        $user = User::factory()->create();
        $counterparty = User::factory()->create();
        $stranger = User::factory()->create();
        $otherStranger = User::factory()->create();

        $asPayer = $this->cashRequest(
            payer: $user,
            receiver: $counterparty,
            scopeType: ScopeTypeEnum::PAIR,
            scopeId: 101,
            requestedAt: now()->subMinute(),
        );
        $asReceiver = $this->cashRequest(
            payer: $counterparty,
            receiver: $user,
            scopeType: ScopeTypeEnum::GROUP,
            scopeId: 202,
            requestedAt: now()->subMinutes(2),
            amount: 900,
            currencyCode: CurrencyCodeEnum::USD,
            tenderAmount: 10_800_000,
            tenderCurrencyCode: CurrencyCodeEnum::UZS,
            reviewedFxRate: '12000.000000000000',
        );
        $unrelated = $this->cashRequest(
            payer: $stranger,
            receiver: $otherStranger,
            scopeType: ScopeTypeEnum::GROUP,
            scopeId: 303,
            requestedAt: now(),
        );
        $expired = $this->cashRequest(
            payer: $user,
            receiver: $counterparty,
            scopeType: ScopeTypeEnum::PAIR,
            scopeId: 404,
            requestedAt: now()->subHours(2),
            expiresAt: now()->subMinute(),
        );
        $confirmed = $this->cashRequest(
            payer: $counterparty,
            receiver: $user,
            scopeType: ScopeTypeEnum::PAIR,
            scopeId: 505,
            requestedAt: now()->subMinutes(3),
            status: CashPaymentRequestStatusEnum::CONFIRMED,
        );

        Sanctum::actingAs($user);

        $response = $this->getJson('/api/me/cash-payment-requests')
            ->assertOk()
            ->assertJsonCount(2, 'data')
            ->assertJsonPath('data.0.id', $asPayer->id)
            ->assertJsonPath('data.0.scope_type', ScopeTypeEnum::PAIR->value)
            ->assertJsonPath('data.0.payer_id', $user->id)
            ->assertJsonPath('data.1.id', $asReceiver->id)
            ->assertJsonPath('data.1.scope_type', ScopeTypeEnum::GROUP->value)
            ->assertJsonPath('data.1.receiver_id', $user->id)
            ->assertJsonPath('data.1.amount', '9.00')
            ->assertJsonPath('data.1.currency_code', CurrencyCodeEnum::USD->value)
            ->assertJsonPath('data.1.tender_amount', '108000.00')
            ->assertJsonPath('data.1.tender_currency_code', CurrencyCodeEnum::UZS->value)
            ->assertJsonPath('data.1.reviewed_fx_rate', '12000.000000000000')
            ->assertJsonPath('pagination.total', 2);

        $ids = collect($response->json('data'))->pluck('id')->map(static fn ($id): int => (int) $id)->all();
        $this->assertSame([$asPayer->id, $asReceiver->id], $ids);
        $this->assertNotContains($unrelated->id, $ids);
        $this->assertNotContains($expired->id, $ids);
        $this->assertNotContains($confirmed->id, $ids);
    }

    public function test_paginates_newest_requests_with_stable_ordering(): void
    {
        $user = User::factory()->create();
        $counterparty = User::factory()->create();
        $requests = collect();

        foreach (range(1, 5) as $minutesAgo) {
            $requests->push($this->cashRequest(
                payer: $minutesAgo % 2 === 0 ? $counterparty : $user,
                receiver: $minutesAgo % 2 === 0 ? $user : $counterparty,
                scopeType: $minutesAgo % 2 === 0 ? ScopeTypeEnum::GROUP : ScopeTypeEnum::PAIR,
                scopeId: 600 + $minutesAgo,
                requestedAt: now()->subMinutes($minutesAgo),
            ));
        }

        Sanctum::actingAs($user);

        $response = $this->getJson('/api/me/cash-payment-requests?per_page=2&page=2')
            ->assertOk()
            ->assertJsonCount(2, 'data')
            ->assertJsonPath('pagination.current_page', 2)
            ->assertJsonPath('pagination.per_page', 2)
            ->assertJsonPath('pagination.last_page', 3)
            ->assertJsonPath('pagination.total', 5)
            ->assertJsonPath('pagination.from', 3)
            ->assertJsonPath('pagination.to', 4)
            ->assertJsonPath('pagination.has_more_pages', true);

        $this->assertSame(
            [$requests[2]->id, $requests[3]->id],
            collect($response->json('data'))->pluck('id')->map(static fn ($id): int => (int) $id)->all(),
        );

        $this->getJson('/api/me/cash-payment-requests?per_page=101')
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['per_page']);
    }

    private function cashRequest(
        User $payer,
        User $receiver,
        ScopeTypeEnum $scopeType,
        int $scopeId,
        \DateTimeInterface $requestedAt,
        int $amount = 10_000,
        CurrencyCodeEnum $currencyCode = CurrencyCodeEnum::UZS,
        ?int $tenderAmount = null,
        ?CurrencyCodeEnum $tenderCurrencyCode = null,
        ?string $reviewedFxRate = null,
        CashPaymentRequestStatusEnum $status = CashPaymentRequestStatusEnum::PENDING,
        ?\DateTimeInterface $expiresAt = null,
    ): CashPaymentRequest {
        return CashPaymentRequest::query()->create([
            'scope_type' => $scopeType,
            'scope_id' => $scopeId,
            'payer_id' => (int) $payer->id,
            'receiver_id' => (int) $receiver->id,
            'amount' => $amount,
            'currency_code' => $currencyCode,
            'tender_amount' => $tenderAmount,
            'tender_currency_code' => $tenderCurrencyCode,
            'reviewed_fx_rate' => $reviewedFxRate,
            'status' => $status,
            'requested_at' => $requestedAt,
            'expires_at' => $expiresAt ?? now()->addHour(),
        ]);
    }
}
