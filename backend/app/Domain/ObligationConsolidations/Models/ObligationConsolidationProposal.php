<?php

declare(strict_types=1);

namespace App\Domain\ObligationConsolidations\Models;

use App\Domain\ObligationConsolidations\Enums\ObligationConsolidationStatusEnum;
use App\Domain\Obligations\Models\Obligation;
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
 * @property int $requester_id
 * @property int $reviewer_id
 * @property int $debtor_id
 * @property int $creditor_id
 * @property int|null $accepted_by_user_id
 * @property int|null $rejected_by_user_id
 * @property int|null $applied_obligation_id
 * @property ObligationConsolidationStatusEnum $status
 * @property string $title
 * @property string|null $period
 * @property Carbon|null $due_date
 * @property CurrencyCodeEnum $target_currency_code
 * @property int $target_amount
 * @property array<string,mixed> $source_totals
 * @property array<string,mixed> $document_payload
 * @property string $document_hash
 * @property string $acceptance_text
 * @property string|null $rejection_reason
 * @property Carbon|null $accepted_at
 * @property Carbon|null $rejected_at
 * @property Carbon|null $expires_at
 * @property Carbon|null $created_at
 * @property Carbon|null $updated_at
 * @property-read Collection<int, ObligationConsolidationItem> $items
 */
final class ObligationConsolidationProposal extends Model
{
    protected $table = 'obligation_consolidation_proposals';

    /** @var array<int, string> */
    protected $fillable = [
        'pair_id',
        'requester_id',
        'reviewer_id',
        'debtor_id',
        'creditor_id',
        'accepted_by_user_id',
        'rejected_by_user_id',
        'applied_obligation_id',
        'status',
        'title',
        'period',
        'due_date',
        'target_currency_code',
        'target_amount',
        'source_totals',
        'document_payload',
        'document_hash',
        'acceptance_text',
        'rejection_reason',
        'accepted_at',
        'rejected_at',
        'expires_at',
    ];

    /** @var array<string, string> */
    protected $casts = [
        'pair_id' => 'int',
        'requester_id' => 'int',
        'reviewer_id' => 'int',
        'debtor_id' => 'int',
        'creditor_id' => 'int',
        'accepted_by_user_id' => 'int',
        'rejected_by_user_id' => 'int',
        'applied_obligation_id' => 'int',
        'status' => ObligationConsolidationStatusEnum::class,
        'due_date' => 'date',
        'target_currency_code' => CurrencyCodeEnum::class,
        'target_amount' => 'int',
        'source_totals' => 'array',
        'document_payload' => 'array',
        'accepted_at' => 'datetime',
        'rejected_at' => 'datetime',
        'expires_at' => 'datetime',
    ];

    public function pair(): BelongsTo
    {
        return $this->belongsTo(Pair::class, 'pair_id');
    }

    public function requester(): BelongsTo
    {
        return $this->belongsTo(User::class, 'requester_id');
    }

    public function reviewer(): BelongsTo
    {
        return $this->belongsTo(User::class, 'reviewer_id');
    }

    public function appliedObligation(): BelongsTo
    {
        return $this->belongsTo(Obligation::class, 'applied_obligation_id');
    }

    public function items(): HasMany
    {
        return $this->hasMany(ObligationConsolidationItem::class, 'proposal_id');
    }
}
