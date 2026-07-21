<?php

declare(strict_types=1);

namespace App\Domain\Debts\Models;

use App\Domain\Debts\Enums\DebtModeEnum;
use App\Domain\Debts\Enums\DebtStatusEnum;
use App\Domain\Groups\Models\Group;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Shared\Enums\CurrencyCodeEnum;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Enums\SplitTypeEnum;
use App\Domain\Users\Models\User;
use Illuminate\Database\Eloquent\Collection;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Support\Carbon;

/**
 * Debt model.
 *
 * Represents a group money collection initiated by a borrower.
 *
 * Modes:
 * - COLLECT_ONLY: members contribute to the borrower; no repayment is expected.
 * - REPAY_EXACT: members contribute to the borrower; borrower must later repay exact amounts.
 *
 * @property int $id
 * @property ScopeTypeEnum $scope_type
 * @property int $scope_id
 * @property int $creator_id
 * @property int $borrower_id
 * @property DebtModeEnum $mode
 * @property CurrencyCodeEnum $currency_code
 * @property string $title
 * @property string|null $note
 * @property string|null $period
 * @property Carbon|null $due_date
 * @property bool $legalization_requested
 * @property SplitTypeEnum $split_type
 * @property DebtStatusEnum $status
 * @property string|null $finalized_amount
 * @property Carbon|null $finalized_at
 * @property Carbon|null $settled_at
 * @property Carbon|null $created_at
 * @property Carbon|null $updated_at
 * @property-read Group|null $group
 * @property-read Pair|null $pair
 * @property-read User $creator
 * @property-read User $borrower
 * @property-read Collection<int, DebtParticipant> $participants
 */
final class Debt extends Model
{
    protected $fillable = [
        'scope_type',
        'scope_id',
        'creator_id',
        'borrower_id',
        'mode',
        'currency_code',
        'title',
        'note',
        'period',
        'due_date',
        'legalization_requested',
        'split_type',
        'status',
        'finalized_amount',
        'finalized_at',
        'settled_at',
    ];

    protected $casts = [
        'scope_type' => ScopeTypeEnum::class,
        'scope_id' => 'int',
        'mode' => DebtModeEnum::class,
        'currency_code' => CurrencyCodeEnum::class,
        'split_type' => SplitTypeEnum::class,
        'status' => DebtStatusEnum::class,
        'finalized_amount' => 'decimal:2',
        'due_date' => 'date',
        'legalization_requested' => 'bool',
        'finalized_at' => 'datetime',
        'settled_at' => 'datetime',
    ];

    public function group(): BelongsTo
    {
        return $this->belongsTo(Group::class, 'scope_id')
            ->where('scope_type', ScopeTypeEnum::GROUP->value);
    }

    public function pair(): BelongsTo
    {
        return $this->belongsTo(Pair::class, 'scope_id')
            ->where('scope_type', ScopeTypeEnum::PAIR->value);
    }

    public function creator(): BelongsTo
    {
        return $this->belongsTo(User::class, 'creator_id');
    }

    public function borrower(): BelongsTo
    {
        return $this->belongsTo(User::class, 'borrower_id');
    }

    public function participants(): HasMany
    {
        return $this->hasMany(DebtParticipant::class);
    }
}
