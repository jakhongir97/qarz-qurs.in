<?php

declare(strict_types=1);

namespace App\Domain\BorrowRequests\Models;

use App\Domain\BorrowRequests\Enums\BorrowRequestDisbursementMethodEnum;
use App\Domain\BorrowRequests\Enums\BorrowRequestDisbursementStatusEnum;
use App\Domain\Users\Models\User;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Support\Carbon;

/**
 * @property int $id
 * @property int $borrow_request_id
 * @property BorrowRequestDisbursementMethodEnum $method
 * @property string|null $provider
 * @property BorrowRequestDisbursementStatusEnum $status
 * @property string|null $provider_reference
 * @property string|null $failure_reason
 * @property int $started_by_user_id
 * @property int|null $handed_over_by_user_id
 * @property int|null $received_by_user_id
 * @property Carbon|null $started_at
 * @property Carbon|null $handed_over_at
 * @property Carbon|null $completed_at
 * @property Carbon|null $failed_at
 * @property Carbon|null $created_at
 * @property Carbon|null $updated_at
 */
final class BorrowRequestDisbursement extends Model
{
    protected $fillable = [
        'borrow_request_id',
        'method',
        'provider',
        'status',
        'provider_reference',
        'failure_reason',
        'started_by_user_id',
        'handed_over_by_user_id',
        'received_by_user_id',
        'started_at',
        'handed_over_at',
        'completed_at',
        'failed_at',
    ];

    protected $casts = [
        'borrow_request_id' => 'int',
        'method' => BorrowRequestDisbursementMethodEnum::class,
        'status' => BorrowRequestDisbursementStatusEnum::class,
        'started_by_user_id' => 'int',
        'handed_over_by_user_id' => 'int',
        'received_by_user_id' => 'int',
        'started_at' => 'datetime',
        'handed_over_at' => 'datetime',
        'completed_at' => 'datetime',
        'failed_at' => 'datetime',
    ];

    public function borrowRequest(): BelongsTo
    {
        return $this->belongsTo(BorrowRequest::class, 'borrow_request_id');
    }

    public function startedBy(): BelongsTo
    {
        return $this->belongsTo(User::class, 'started_by_user_id');
    }

    public function handedOverBy(): BelongsTo
    {
        return $this->belongsTo(User::class, 'handed_over_by_user_id');
    }

    public function receivedBy(): BelongsTo
    {
        return $this->belongsTo(User::class, 'received_by_user_id');
    }
}
