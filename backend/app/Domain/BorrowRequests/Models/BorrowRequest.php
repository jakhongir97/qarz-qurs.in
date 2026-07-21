<?php

declare(strict_types=1);

namespace App\Domain\BorrowRequests\Models;

use App\Domain\BorrowRequests\Enums\BorrowRequestStatusEnum;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Shared\Enums\CurrencyCodeEnum;
use App\Domain\Users\Models\User;
use Illuminate\Database\Eloquent\Collection;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Support\Carbon;

/**
 * @property int $id
 * @property int $pair_id
 * @property int $creator_id
 * @property int $borrower_id
 * @property int $lender_id
 * @property string $title
 * @property string|null $note
 * @property string $amount
 * @property CurrencyCodeEnum $currency_code
 * @property BorrowRequestStatusEnum $status
 * @property Carbon|null $accepted_at
 * @property Carbon|null $rejected_at
 * @property Carbon|null $funded_at
 * @property Carbon|null $settled_at
 * @property Carbon|null $created_at
 * @property Carbon|null $updated_at
 * @property-read Pair $pair
 * @property-read User $creator
 * @property-read User $borrower
 * @property-read User $lender
 * @property-read Collection<int, BorrowRequestDisbursement> $disbursements
 * @property-read Collection<int, BorrowRequestEvent> $events
 */
final class BorrowRequest extends Model
{
    protected $fillable = [
        'pair_id',
        'creator_id',
        'borrower_id',
        'lender_id',
        'title',
        'note',
        'amount',
        'currency_code',
        'status',
        'accepted_at',
        'rejected_at',
        'funded_at',
        'settled_at',
    ];

    protected $casts = [
        'pair_id' => 'int',
        'creator_id' => 'int',
        'borrower_id' => 'int',
        'lender_id' => 'int',
        'amount' => 'decimal:2',
        'currency_code' => CurrencyCodeEnum::class,
        'status' => BorrowRequestStatusEnum::class,
        'accepted_at' => 'datetime',
        'rejected_at' => 'datetime',
        'funded_at' => 'datetime',
        'settled_at' => 'datetime',
    ];

    public function pair(): BelongsTo
    {
        return $this->belongsTo(Pair::class, 'pair_id');
    }

    public function creator(): BelongsTo
    {
        return $this->belongsTo(User::class, 'creator_id');
    }

    public function borrower(): BelongsTo
    {
        return $this->belongsTo(User::class, 'borrower_id');
    }

    public function lender(): BelongsTo
    {
        return $this->belongsTo(User::class, 'lender_id');
    }

    public function disbursements(): HasMany
    {
        return $this->hasMany(BorrowRequestDisbursement::class, 'borrow_request_id');
    }

    public function events(): HasMany
    {
        return $this->hasMany(BorrowRequestEvent::class, 'borrow_request_id');
    }
}
