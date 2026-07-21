<?php

declare(strict_types=1);

namespace App\Domain\Debts\Models;

use App\Domain\Debts\Enums\DebtParticipantStatusEnum;
use App\Domain\Users\Models\User;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Support\Carbon;

/**
 * DebtParticipant.
 *
 * Planned contributor for a debt (fundraise).
 *
 * @property int $id
 * @property int $debt_id
 * @property int $user_id
 * @property string $planned_amount
 * @property DebtParticipantStatusEnum $status
 * @property Carbon|null $created_at
 * @property Carbon|null $updated_at
 *
 * @property-read Debt $debt
 * @property-read User $user
 */
final class DebtParticipant extends Model
{
    protected $fillable = [
        'debt_id',
        'user_id',
        'planned_amount',
        'status',
    ];

    protected $casts = [
        'planned_amount' => 'decimal:2',
        'status' => DebtParticipantStatusEnum::class,
    ];

    public function debt(): BelongsTo
    {
        return $this->belongsTo(Debt::class);
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }
}
