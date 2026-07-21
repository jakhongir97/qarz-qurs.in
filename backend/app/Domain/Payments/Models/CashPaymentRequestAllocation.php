<?php

declare(strict_types=1);

namespace App\Domain\Payments\Models;

use App\Domain\Obligations\Models\Obligation;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

/**
 * @property int $id
 * @property int $cash_payment_request_id
 * @property int $obligation_id
 * @property int $amount
 *
 * @property-read CashPaymentRequest $cashPaymentRequest
 * @property-read Obligation $obligation
 */
final class CashPaymentRequestAllocation extends Model
{
    protected $fillable = [
        'cash_payment_request_id',
        'obligation_id',
        'amount',
    ];

    protected $casts = [
        'cash_payment_request_id' => 'int',
        'obligation_id' => 'int',
        'amount' => 'int',
    ];

    public function cashPaymentRequest(): BelongsTo
    {
        return $this->belongsTo(CashPaymentRequest::class, 'cash_payment_request_id');
    }

    public function obligation(): BelongsTo
    {
        return $this->belongsTo(Obligation::class, 'obligation_id');
    }
}
