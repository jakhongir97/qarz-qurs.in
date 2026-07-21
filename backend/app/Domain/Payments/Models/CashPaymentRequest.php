<?php

declare(strict_types=1);

namespace App\Domain\Payments\Models;

use App\Domain\Groups\Models\Group;
use App\Domain\Obligations\Models\ObligationPayment;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Payments\Enums\CashPaymentRequestStatusEnum;
use App\Domain\Shared\Enums\CurrencyCodeEnum;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Users\Models\User;
use Illuminate\Database\Eloquent\Collection;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Support\Carbon;

/**
 * @property int $id
 * @property ScopeTypeEnum $scope_type
 * @property int $scope_id
 * @property int $payer_id
 * @property int $receiver_id
 * @property int|null $confirmed_payment_id
 * @property int $amount
 * @property CurrencyCodeEnum $currency_code
 * @property int|null $tender_amount
 * @property CurrencyCodeEnum|null $tender_currency_code
 * @property string|null $reviewed_fx_rate
 * @property CashPaymentRequestStatusEnum $status
 * @property string|null $idempotency_key
 * @property string|null $failure_reason
 * @property Carbon $requested_at
 * @property Carbon|null $confirmed_at
 * @property Carbon|null $cancelled_at
 * @property Carbon|null $disputed_at
 * @property Carbon|null $expires_at
 * @property Carbon|null $created_at
 * @property Carbon|null $updated_at
 *
 * @property-read User $payer
 * @property-read User $receiver
 * @property-read ObligationPayment|null $confirmedPayment
 * @property-read Collection<int, CashPaymentRequestAllocation> $allocations
 */
final class CashPaymentRequest extends Model
{
    protected $fillable = [
        'scope_type',
        'scope_id',
        'payer_id',
        'receiver_id',
        'confirmed_payment_id',
        'amount',
        'currency_code',
        'tender_amount',
        'tender_currency_code',
        'reviewed_fx_rate',
        'status',
        'idempotency_key',
        'failure_reason',
        'requested_at',
        'confirmed_at',
        'cancelled_at',
        'disputed_at',
        'expires_at',
    ];

    protected $casts = [
        'scope_type' => ScopeTypeEnum::class,
        'scope_id' => 'int',
        'payer_id' => 'int',
        'receiver_id' => 'int',
        'confirmed_payment_id' => 'int',
        'amount' => 'int',
        'currency_code' => CurrencyCodeEnum::class,
        'tender_amount' => 'int',
        'tender_currency_code' => CurrencyCodeEnum::class,
        'status' => CashPaymentRequestStatusEnum::class,
        'requested_at' => 'datetime',
        'confirmed_at' => 'datetime',
        'cancelled_at' => 'datetime',
        'disputed_at' => 'datetime',
        'expires_at' => 'datetime',
    ];

    public function group(): BelongsTo
    {
        return $this->belongsTo(Group::class, 'scope_id')
            ->where($this->getTable() . '.scope_type', ScopeTypeEnum::GROUP->value);
    }

    public function pair(): BelongsTo
    {
        return $this->belongsTo(Pair::class, 'scope_id')
            ->where($this->getTable() . '.scope_type', ScopeTypeEnum::PAIR->value);
    }

    public function payer(): BelongsTo
    {
        return $this->belongsTo(User::class, 'payer_id');
    }

    public function receiver(): BelongsTo
    {
        return $this->belongsTo(User::class, 'receiver_id');
    }

    public function confirmedPayment(): BelongsTo
    {
        return $this->belongsTo(ObligationPayment::class, 'confirmed_payment_id');
    }

    public function allocations(): HasMany
    {
        return $this->hasMany(CashPaymentRequestAllocation::class, 'cash_payment_request_id');
    }

    public function isExpired(?Carbon $at = null): bool
    {
        $at ??= now();
        $deadline = $this->expires_at?->copy();
        if (! $deadline instanceof Carbon && $this->requested_at instanceof Carbon) {
            $deadline = $this->requested_at->copy()->addMinutes(
                max((int) config('payments.cash_requests.expires_minutes', 1440), 1)
            );
        }

        return $deadline instanceof Carbon && $deadline->lte($at);
    }
}
