<?php

declare(strict_types=1);

namespace App\Domain\Obligations\Models;

use App\Domain\Groups\Models\Group;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Users\Models\User;
use Illuminate\Database\Eloquent\Collection;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Support\Carbon;

/**
 * @property int $id
 * @property int $scope_type
 * @property int $scope_id
 * @property int $payer_id
 * @property int $amount
 * @property string|null $idempotency_key
 * @property Carbon $paid_at
 * @property Carbon|null $created_at
 * @property Carbon|null $updated_at
 *
 * @property-read Group|null $group
 * @property-read Pair|null $pair
 * @property-read User $payer
 * @property-read Collection<int, ObligationPaymentAllocation> $allocations
 */
final class ObligationPayment extends Model
{
    protected $table = 'obligation_payments';

    /** @var array<int, string> */
    protected $fillable = [
        'scope_type',
        'scope_id',
        'payer_id',
        'amount',
        'paid_at',
        'idempotency_key',
    ];

    /** @var array<string, string> */
    protected $casts = [
        'scope_type' => 'int',
        'scope_id' => 'int',
        'payer_id' => 'int',
        'amount' => 'int',
        'paid_at' => 'datetime',
        'idempotency_key' => 'string',
    ];

    public function group(): BelongsTo
    {
        return $this->belongsTo(Group::class, 'scope_id');
    }

    public function pair(): BelongsTo
    {
        return $this->belongsTo(Pair::class, 'scope_id');
    }

    public function payer(): BelongsTo
    {
        return $this->belongsTo(User::class, 'payer_id');
    }

    public function allocations(): HasMany
    {
        return $this->hasMany(ObligationPaymentAllocation::class, 'payment_id');
    }
}
