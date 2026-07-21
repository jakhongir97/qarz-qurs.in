<?php

declare(strict_types=1);

namespace App\Domain\BorrowRequests\Models;

use App\Domain\Users\Models\User;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

final class BorrowRequestEvent extends Model
{
    protected $fillable = [
        'borrow_request_id',
        'actor_id',
        'type',
        'payload',
    ];

    protected $casts = [
        'borrow_request_id' => 'int',
        'actor_id' => 'int',
        'payload' => 'array',
    ];

    public function borrowRequest(): BelongsTo
    {
        return $this->belongsTo(BorrowRequest::class, 'borrow_request_id');
    }

    public function actor(): BelongsTo
    {
        return $this->belongsTo(User::class, 'actor_id');
    }
}
