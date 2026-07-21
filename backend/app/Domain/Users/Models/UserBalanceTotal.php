<?php

declare(strict_types=1);

namespace App\Domain\Users\Models;

use App\Domain\Shared\Enums\CurrencyCodeEnum;
use App\Domain\Users\Enums\UserBalanceTypeEnum;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

/**
 * @property int $id
 * @property int $user_id
 * @property UserBalanceTypeEnum $balance_type
 * @property CurrencyCodeEnum $currency_code
 * @property int $amount_minor
 */
final class UserBalanceTotal extends Model
{
    /** @var string */
    protected $table = 'user_balance_totals';

    /** @var array<int, string> */
    protected $fillable = [
        'user_id',
        'balance_type',
        'currency_code',
        'amount_minor',
    ];

    /** @var array<string, string> */
    protected $casts = [
        'user_id' => 'int',
        'balance_type' => UserBalanceTypeEnum::class,
        'currency_code' => CurrencyCodeEnum::class,
        'amount_minor' => 'int',
    ];

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class, 'user_id');
    }
}
