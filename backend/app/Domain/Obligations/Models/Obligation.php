<?php

declare(strict_types=1);

namespace App\Domain\Obligations\Models;

use App\Domain\Obligations\Enums\ObligationSourceTypeEnum;
use App\Domain\Obligations\Enums\ObligationStatusEnum;
use App\Domain\Groups\Models\Group;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Shared\Enums\CurrencyCodeEnum;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Users\Models\User;
use Illuminate\Database\Eloquent\Collection;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Support\Carbon;

/**
 * Class Obligation
 *
 * One ledger line: debtor owes creditor an amount within a scope,
 * derived from a source (Expense or Debt).
 *
 * @property int $id
 * @property ScopeTypeEnum $scope_type
 * @property int $scope_id
 * @property ObligationSourceTypeEnum $source_type
 * @property int $source_id
 * @property int $creditor_id
 * @property int $debtor_id
 * @property int $amount
 * @property CurrencyCodeEnum $currency_code
 * @property ObligationStatusEnum $status
 * @property Carbon|null $settled_at
 * @property Carbon|null $created_at
 * @property Carbon|null $updated_at
 *
 * @property-read Group|null $group
 * @property-read Pair|null $pair
 * @property-read User $creditor
 * @property-read User $debtor
 * @property-read Collection<int, ObligationPaymentAllocation> $allocations
 */
final class Obligation extends Model
{
    /** @var string */
    protected $table = 'obligations';

    /** @var array<int, string> */
    protected $fillable = [
        'scope_type',
        'scope_id',
        'source_type',
        'source_id',
        'creditor_id',
        'debtor_id',
        'amount',
        'currency_code',
        'status',
        'settled_at',
    ];

    /** @var array<string, string> */
    protected $casts = [
        'scope_type' => ScopeTypeEnum::class,
        'scope_id' => 'int',
        'source_type' => ObligationSourceTypeEnum::class,
        'source_id' => 'int',
        'creditor_id' => 'int',
        'debtor_id' => 'int',
        'amount' => 'int',
        'currency_code' => CurrencyCodeEnum::class,
        'status' => ObligationStatusEnum::class,
        'settled_at' => 'datetime',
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

    public function creditor(): BelongsTo
    {
        return $this->belongsTo(User::class, 'creditor_id');
    }

    public function debtor(): BelongsTo
    {
        return $this->belongsTo(User::class, 'debtor_id');
    }

    public function allocations(): HasMany
    {
        return $this->hasMany(ObligationPaymentAllocation::class, 'obligation_id');
    }

    public function sourceTypeEnum(): ObligationSourceTypeEnum
    {
        return $this->source_type;
    }

    public function statusEnum(): ObligationStatusEnum
    {
        return $this->status;
    }

    public function scopeTypeEnum(): ScopeTypeEnum
    {
        return $this->scope_type;
    }

    public function remainingAmount(): int
    {
        $paid = (int) $this->allocations()->sum('amount');
        $remaining = (int) $this->amount - $paid;

        return max($remaining, 0);
    }
}
