<?php

declare(strict_types=1);

namespace App\Domain\Debts\Actions\Core;

use App\Domain\Debts\Models\Debt;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;

final class ShowDebtCoreAction
{
    public function execute(ScopeTypeEnum $scopeType, int $scopeId, Debt $debt): Debt
    {
        $debtScopeType = $debt->scope_type instanceof \BackedEnum
            ? $debt->scope_type->value
            : (int) $debt->scope_type;

        if ($debtScopeType !== $scopeType->value || (int) $debt->scope_id !== $scopeId) {
            throw new DomainException(
                message: 'Debt does not belong to this scope.',
                status: 404,
                codeKey: 'debt.not_in_scope'
            );
        }

        return $debt;
    }
}
