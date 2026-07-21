<?php

declare(strict_types=1);

namespace App\Domain\Debts\Actions\Core;

use App\Domain\Debts\Enums\DebtStatusEnum;
use App\Domain\Debts\Models\Debt;
use App\Domain\Obligations\Enums\ObligationSourceTypeEnum;
use App\Domain\Obligations\Models\Obligation;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;
use Illuminate\Support\Facades\DB;
use Throwable;

final class DeleteDebtCoreAction
{
    /**
     * Delete draft debt in a scope-safe and ledger-safe way.
     *
     * @return array{id:int,deleted:bool}
     * @throws Throwable
     */
    public function execute(
        ScopeTypeEnum $scopeType,
        int $scopeId,
        Debt $debt,
        int $actorId,
    ): array {
        $debtScopeType = $debt->scope_type instanceof \BackedEnum
            ? $debt->scope_type->value
            : (int) $debt->scope_type;

        if ($debtScopeType !== $scopeType->value || (int) $debt->scope_id !== (int) $scopeId) {
            throw new DomainException(
                message: 'Debt does not belong to this scope.',
                status: 404,
                codeKey: 'debt.not_in_scope'
            );
        }

        if ((int) $debt->creator_id !== (int) $actorId) {
            throw new DomainException(
                message: 'Only the debt creator can delete.',
                status: 403,
                codeKey: 'debt.only_creator_allowed'
            );
        }

        if ($debt->status !== DebtStatusEnum::DRAFT) {
            throw new DomainException(
                message: 'Only draft debts can be deleted.',
                status: 409,
                codeKey: 'debt.not_draft'
            );
        }

        return DB::transaction(function () use ($scopeType, $scopeId, $debt, $actorId): array {
            /** @var Debt $locked */
            $locked = Debt::query()
                ->whereKey((int) $debt->id)
                ->lockForUpdate()
                ->firstOrFail();

            $lockedScopeType = $locked->scope_type instanceof \BackedEnum
                ? $locked->scope_type->value
                : (int) $locked->scope_type;

            if ($lockedScopeType !== $scopeType->value || (int) $locked->scope_id !== (int) $scopeId) {
                throw new DomainException(
                    message: 'Debt does not belong to this scope.',
                    status: 404,
                    codeKey: 'debt.not_in_scope'
                );
            }

            if ((int) $locked->creator_id !== (int) $actorId) {
                throw new DomainException(
                    message: 'Only the debt creator can delete.',
                    status: 403,
                    codeKey: 'debt.only_creator_allowed'
                );
            }

            if ($locked->status !== DebtStatusEnum::DRAFT) {
                throw new DomainException(
                    message: 'Only draft debts can be deleted.',
                    status: 409,
                    codeKey: 'debt.not_draft'
                );
            }

            $hasObligations = Obligation::query()
                ->where('scope_type', $scopeType->value)
                ->where('scope_id', (int) $scopeId)
                ->where('source_type', ObligationSourceTypeEnum::DEBT->value)
                ->where('source_id', (int) $locked->id)
                ->exists();

            if ($hasObligations) {
                throw new DomainException(
                    message: 'Debt cannot be deleted after obligations are created.',
                    status: 409,
                    codeKey: 'debt.delete_has_obligations'
                );
            }

            $id = (int) $locked->id;
            $locked->delete();

            return [
                'id' => $id,
                'deleted' => true,
            ];
        });
    }
}
