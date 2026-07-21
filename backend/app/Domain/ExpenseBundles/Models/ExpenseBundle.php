<?php

declare(strict_types=1);

namespace App\Domain\ExpenseBundles\Models;

use App\Domain\Groups\Models\Group;
use App\Domain\Users\Models\User;
use App\Domain\Expenses\Models\Expense;
use App\Domain\ExpenseBundles\Enums\ExpenseBundleStatusEnum;
use App\Domain\Obligations\Enums\ObligationSourceTypeEnum;
use App\Domain\Obligations\Models\Obligation;
use Illuminate\Database\Eloquent\Collection;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Support\Carbon;

/**
 * ExpenseBundle model.
 *
 * Logical container for grouping multiple expenses
 * (e.g. "Trip to Spain", "Wedding costs").
 *
 * Bundles do NOT handle money directly.
 * All financial logic stays in Expense.
 *
 * @property int $id
 * @property int $group_id
 * @property int $creator_id
 * @property string $title
 * @property string|null $note
 * @property ExpenseBundleStatusEnum $status
 * @property Carbon|null $finalized_at
 * @property Carbon|null $settled_at
 * @property Carbon|null $created_at
 * @property Carbon|null $updated_at
 *
 * @property-read Group $group
 * @property-read User $creator
 * @property-read Collection<int, Expense> $expenses
 * @property-read Collection<int, Obligation> $obligations
 */
final class ExpenseBundle extends Model
{
    use HasFactory;

    protected $fillable = [
        'group_id',
        'creator_id',
        'title',
        'note',
        'status',
        'finalized_at',
        'settled_at',
    ];

    protected $casts = [
        'status' => ExpenseBundleStatusEnum::class,
        'finalized_at' => 'datetime',
        'settled_at' => 'datetime',
    ];

    public function group(): BelongsTo
    {
        return $this->belongsTo(Group::class);
    }

    public function creator(): BelongsTo
    {
        return $this->belongsTo(User::class, 'creator_id');
    }

    public function expenses(): BelongsToMany
    {
        return $this->belongsToMany(
            Expense::class,
            'expense_bundle_items',
            'bundle_id',
            'expense_id'
        )
            ->using(ExpenseBundleItem::class)
            ->withTimestamps();
    }

    public function obligations(): HasMany
    {
        return $this->hasMany(Obligation::class, 'source_id', 'id')
            ->where('source_type', ObligationSourceTypeEnum::EXPENSE_BUNDLE);
    }
}
