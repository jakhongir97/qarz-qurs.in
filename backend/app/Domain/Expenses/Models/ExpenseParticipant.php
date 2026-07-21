<?php

declare(strict_types=1);

namespace App\Domain\Expenses\Models;

use App\Domain\Expenses\Enums\ExpenseParticipantStatusEnum;
use App\Domain\Users\Models\User;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Support\Carbon;

/**
 * ExpenseParticipant model.
 *
 * Represents a participant in an expense and their target share (minor units).
 *
 * @property int $id
 * @property int $expense_id
 * @property int $user_id
 * @property int|null $share_amount
 * @property ExpenseParticipantStatusEnum $status
 * @property Carbon|null $created_at
 * @property Carbon|null $updated_at
 *
 * @property-read Expense $expense
 * @property-read User $user
 */
final class ExpenseParticipant extends Model
{
    use HasFactory;

    protected $fillable = [
        'expense_id',
        'user_id',
        'share_amount',
        'status',
    ];

    protected $casts = [
        'share_amount' => 'integer',
        'status' => ExpenseParticipantStatusEnum::class,
    ];

    public function expense(): BelongsTo
    {
        return $this->belongsTo(Expense::class);
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }
}
