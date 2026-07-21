<?php

declare(strict_types=1);

namespace App\Domain\Obligations\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Support\Carbon;

/**
 * @property int $id
 * @property int $payment_id
 * @property int $obligation_id
 * @property int $amount
 * @property Carbon|null $created_at
 * @property Carbon|null $updated_at
 *
 * @property-read ObligationPayment $payment
 * @property-read Obligation $obligation
 */
final class ObligationPaymentAllocation extends Model
{
    /** @var string */
    protected $table = 'obligation_payment_allocations';

    /** @var array<int, string> */
    protected $fillable = [
        'payment_id',
        'obligation_id',
        'amount',
    ];

    /** @var array<string, string> */
    protected $casts = [
        'payment_id' => 'int',
        'obligation_id' => 'int',
        'amount' => 'int',
    ];

    public function payment(): BelongsTo
    {
        return $this->belongsTo(ObligationPayment::class, 'payment_id');
    }

    public function obligation(): BelongsTo
    {
        return $this->belongsTo(Obligation::class, 'obligation_id');
    }
}
