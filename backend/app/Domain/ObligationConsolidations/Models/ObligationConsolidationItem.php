<?php

declare(strict_types=1);

namespace App\Domain\ObligationConsolidations\Models;

use App\Domain\Obligations\Enums\ObligationSourceTypeEnum;
use App\Domain\Obligations\Models\Obligation;
use App\Domain\Shared\Enums\CurrencyCodeEnum;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Support\Carbon;

/**
 * @property int $id
 * @property int $proposal_id
 * @property int $obligation_id
 * @property int|null $active_obligation_id
 * @property ObligationSourceTypeEnum $source_type
 * @property int $source_id
 * @property string|null $source_title
 * @property string|null $source_period
 * @property Carbon|null $source_due_date
 * @property CurrencyCodeEnum $original_currency_code
 * @property int $original_amount
 * @property int $remaining_amount
 * @property int $converted_amount
 * @property string $fx_rate
 * @property array<string,mixed> $item_payload
 */
final class ObligationConsolidationItem extends Model
{
    protected $table = 'obligation_consolidation_items';

    /** @var array<int, string> */
    protected $fillable = [
        'proposal_id',
        'obligation_id',
        'active_obligation_id',
        'source_type',
        'source_id',
        'source_title',
        'source_period',
        'source_due_date',
        'original_currency_code',
        'original_amount',
        'remaining_amount',
        'converted_amount',
        'fx_rate',
        'item_payload',
    ];

    /** @var array<string, string> */
    protected $casts = [
        'proposal_id' => 'int',
        'obligation_id' => 'int',
        'active_obligation_id' => 'int',
        'source_type' => ObligationSourceTypeEnum::class,
        'source_id' => 'int',
        'source_due_date' => 'date',
        'original_currency_code' => CurrencyCodeEnum::class,
        'original_amount' => 'int',
        'remaining_amount' => 'int',
        'converted_amount' => 'int',
        'item_payload' => 'array',
    ];

    public function proposal(): BelongsTo
    {
        return $this->belongsTo(ObligationConsolidationProposal::class, 'proposal_id');
    }

    public function obligation(): BelongsTo
    {
        return $this->belongsTo(Obligation::class, 'obligation_id');
    }
}
