<?php

declare(strict_types=1);

namespace App\Domain\Debts\Actions\Core;

use App\Domain\Debts\Enums\DebtModeEnum;
use App\Domain\Debts\Enums\DebtStatusEnum;
use App\Domain\Debts\Models\Debt;
use App\Domain\Shared\Enums\CurrencyCodeEnum;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Enums\SplitTypeEnum;
use Illuminate\Support\Facades\DB;
use Throwable;

final readonly class CreateDebtCoreAction
{
    /**
     * Creates a debt in a given scope (GROUP/PAIR). No membership checks here.
     *
     * @throws Throwable
     */
    public function execute(
        ScopeTypeEnum $scopeType,
        int $scopeId,
        int $actorId,
        string $title,
        ?string $note,
        ?string $period,
        ?string $dueDate,
        bool $legalizationRequested,
        DebtModeEnum $mode,
        CurrencyCodeEnum $currencyCode,
        SplitTypeEnum $splitType,
        int $borrowerId,
    ): Debt {
        return DB::transaction(function () use (
            $scopeType,
            $scopeId,
            $actorId,
            $title,
            $note,
            $period,
            $dueDate,
            $legalizationRequested,
            $mode,
            $currencyCode,
            $splitType,
            $borrowerId,
        ): Debt {
            /** @var Debt $debt */
            $debt = Debt::query()->create([
                'scope_type' => $scopeType,
                'scope_id' => $scopeId,
                'creator_id' => $actorId,
                'borrower_id' => $borrowerId,
                'title' => $title,
                'note' => $note,
                'period' => $period,
                'due_date' => $dueDate,
                'legalization_requested' => $legalizationRequested,
                'mode' => $mode,
                'currency_code' => $currencyCode,
                'split_type' => $splitType,
                'status' => DebtStatusEnum::DRAFT,
                'finalized_amount' => null,
                'finalized_at' => null,
            ]);

            return $debt->refresh();
        });
    }
}
