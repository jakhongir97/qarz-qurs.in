<?php

declare(strict_types=1);

namespace App\Domain\Groups\Models;

use App\Domain\Groups\Enums\GroupStatusEnum;
use App\Domain\Users\Models\User;
use App\Domain\Debts\Models\Debt;
use App\Domain\Expenses\Models\Expense;
use App\Domain\ExpenseBundles\Models\ExpenseBundle;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Obligations\Models\Obligation;
use Illuminate\Database\Eloquent\Collection;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Support\Carbon;

/**
 * App Models Group
 *
 * @property int $id
 * @property int $owner_id
 * @property string $title
 * @property string|null $description
 * @property GroupStatusEnum $status
 * @property Carbon $created_at
 * @property Carbon $updated_at
 *
 * Relations
 * @property-read User $owner
 * @property-read Collection<int, GroupMember> $members
 * @property-read Collection<int, Debt> $debts
 * @property-read Collection<int, Expense> $expenses
 * @property-read Collection<int, Obligation> $obligations
 * @property-read Collection<int, ExpenseBundle> $bundles
 */
final class Group extends Model
{
    protected $fillable = [
        'owner_id',
        'title',
        'description',
        'status',
    ];

    protected $casts = [
        'status' => GroupStatusEnum::class,
    ];

    public function owner(): BelongsTo
    {
        return $this->belongsTo(User::class, 'owner_id');
    }

    public function members(): HasMany
    {
        return $this->hasMany(GroupMember::class, 'group_id');
    }

    public function hasUser(int $userId, bool $onlyActive = true): bool
    {
        return $this->members()
            ->where('user_id', $userId)
            ->when($onlyActive, static fn ($q) => $q->whereNull('left_at'))
            ->exists();
    }

    public function debts(): HasMany
    {
        return $this->hasMany(Debt::class, 'scope_id')
            ->where('scope_type', ScopeTypeEnum::GROUP->value);
    }

    public function expenses(): HasMany
    {
        return $this->hasMany(Expense::class, 'scope_id')
            ->where('scope_type', ScopeTypeEnum::GROUP->value);
    }

    public function obligations(): HasMany
    {
        return $this->hasMany(Obligation::class, 'scope_id')
            ->where('scope_type', ScopeTypeEnum::GROUP->value);
    }

    /**
     * Route-model binding expects `bundles()` when the child route parameter is `{bundle}`.
     *
     * @return HasMany<ExpenseBundle>
     */
    public function bundles(): HasMany
    {
        return $this->hasMany(ExpenseBundle::class, 'group_id');
    }
}
