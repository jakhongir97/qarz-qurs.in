<?php

declare(strict_types=1);

namespace App\Domain\ExpenseBundles\Models;

use App\Domain\Expenses\Models\Expense;
use Illuminate\Database\Eloquent\Relations\Pivot;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Support\Carbon;

/**
 * ExpenseBundleItem
 *
 * Pivot-like model linking an ExpenseBundle with an Expense.
 * This model represents bundle composition only and contains no business logic.
 *
 * @property int $id
 * @property int $bundle_id
 * @property int $expense_id
 * @property Carbon|null $created_at
 * @property Carbon|null $updated_at
 *
 * Relations
 * @property-read ExpenseBundle $bundle
 * @property-read Expense $expense
 */
final class ExpenseBundleItem extends Pivot
{
    protected $table = 'expense_bundle_items';

    public $incrementing = true;

    protected $fillable = [
        'bundle_id',
        'expense_id',
    ];

    public function bundle(): BelongsTo
    {
        return $this->belongsTo(ExpenseBundle::class, 'bundle_id');
    }

    public function expense(): BelongsTo
    {
        return $this->belongsTo(Expense::class, 'expense_id');
    }
}
