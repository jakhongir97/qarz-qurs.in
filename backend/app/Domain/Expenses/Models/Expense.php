<?php

declare(strict_types=1);

namespace App\Domain\Expenses\Models;

use App\Domain\ExpenseBundles\Models\ExpenseBundle;
use App\Domain\Expenses\Enums\ExpenseStatusEnum;
use App\Domain\Groups\Models\Group;
use App\Domain\Obligations\Enums\ObligationSourceTypeEnum;
use App\Domain\Obligations\Models\Obligation;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Shared\Enums\CurrencyCodeEnum;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Enums\SplitTypeEnum;
use App\Domain\Users\Models\User;
use Illuminate\Database\Eloquent\Collection;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Support\Carbon;

/**
 * Expense
 *
 * @property int $id
 * @property ScopeTypeEnum $scope_type
 * @property int $scope_id
 * @property int $creator_id
 * @property int|null $paid_by_user_id
 * @property string $title
 * @property string|null $note
 * @property string|null $period
 * @property Carbon|null $due_date
 * @property bool $legalization_requested
 * @property CurrencyCodeEnum $currency_code
 * @property ExpenseStatusEnum $status
 * @property SplitTypeEnum $split_type
 * @property int $planned_amount Planned total (minor units)
 * @property int|null $bundle_id
 * @property int $total_paid Integer (minor units)
 * @property Carbon|null $finalized_at
 * @property Carbon|null $settled_at
 * @property Carbon|null $created_at
 * @property Carbon|null $updated_at
 *
 * Relations
 * @property-read Group|null $group
 * @property-read Pair|null $pair
 * @property-read User $creator
 * @property-read User|null $paidBy
 * @property-read ExpenseBundle|null $bundle
 * @property-read Collection<int, ExpenseParticipant> $participants
 * @property-read Collection<int, Obligation> $obligations
 */
final class Expense extends Model
{
    use HasFactory;

    /** @var array<int, string> */
    protected $fillable = [
        'scope_type',
        'scope_id',
        'creator_id',
        'paid_by_user_id',
        'title',
        'note',
        'period',
        'due_date',
        'legalization_requested',
        'currency_code',
        'status',
        'split_type',
        'planned_amount',
        'bundle_id',
        'total_paid',
        'finalized_at',
        'settled_at',
    ];

    /** @var array<string, string> */
    protected $casts = [
        'scope_type' => ScopeTypeEnum::class,
        'scope_id' => 'int',
        'currency_code' => CurrencyCodeEnum::class,
        'status' => ExpenseStatusEnum::class,
        'split_type' => SplitTypeEnum::class,
        'planned_amount' => 'int',
        'bundle_id' => 'int',
        'paid_by_user_id' => 'int',
        'total_paid' => 'int',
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

    public function paidBy(): BelongsTo
    {
        return $this->belongsTo(User::class, 'paid_by_user_id');
    }

    public function bundle(): BelongsTo
    {
        return $this->belongsTo(ExpenseBundle::class, 'bundle_id');
    }

    public function participants(): HasMany
    {
        return $this->hasMany(ExpenseParticipant::class, 'expense_id');
    }

    public function obligations(): HasMany
    {
        return $this->hasMany(
            Obligation::class,
            'source_id'
        )->where('source_type', ObligationSourceTypeEnum::EXPENSE->value);
    }
}
