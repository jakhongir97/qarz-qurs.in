<?php

declare(strict_types=1);

namespace App\Domain\Users\Actions;

use App\Domain\BorrowRequests\Enums\BorrowRequestDisbursementStatusEnum;
use App\Domain\BorrowRequests\Enums\BorrowRequestStatusEnum;
use App\Domain\Debts\Enums\DebtParticipantStatusEnum;
use App\Domain\Debts\Enums\DebtStatusEnum;
use App\Domain\Expenses\Enums\ExpenseParticipantStatusEnum;
use App\Domain\Expenses\Enums\ExpenseStatusEnum;
use App\Domain\Obligations\Enums\ObligationStatusEnum;
use App\Domain\Payments\Support\ActiveCashPaymentRequestQuery;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;
use Illuminate\Database\Query\Builder;
use Illuminate\Support\Facades\DB;

final class FinancialExitGuardAction
{
    public function assertGroupCanBeArchived(int $groupId): void
    {
        if (DB::table('obligations')
            ->where('scope_type', ScopeTypeEnum::GROUP->value)
            ->where('scope_id', $groupId)
            ->where('status', ObligationStatusEnum::OPEN->value)
            ->exists()) {
            throw new DomainException(
                message: 'Settle all open group obligations before archiving.',
                status: 409,
                codeKey: 'group.archive_has_open_obligations'
            );
        }

        $pendingExpenseStatuses = [
            ExpenseStatusEnum::APPROVAL_PENDING->value,
            ExpenseStatusEnum::PARTIALLY_ACCEPTED->value,
        ];
        $pendingDebtStatuses = [
            DebtStatusEnum::APPROVAL_PENDING->value,
            DebtStatusEnum::PARTIALLY_ACCEPTED->value,
        ];
        $hasPendingApprovals = DB::table('expenses')
            ->where('scope_type', ScopeTypeEnum::GROUP->value)
            ->where('scope_id', $groupId)
            ->whereIn('status', $pendingExpenseStatuses)
            ->exists()
            || DB::table('debts')
                ->where('scope_type', ScopeTypeEnum::GROUP->value)
                ->where('scope_id', $groupId)
                ->whereIn('status', $pendingDebtStatuses)
                ->exists();

        if ($hasPendingApprovals) {
            throw new DomainException(
                message: 'Resolve pending group financial approvals before archiving.',
                status: 409,
                codeKey: 'group.archive_has_pending_financial_approvals'
            );
        }

        $activeCashPayments = DB::table('cash_payment_requests as cpr');
        ActiveCashPaymentRequestQuery::apply($activeCashPayments, now());

        if ($activeCashPayments
            ->where('cpr.scope_type', ScopeTypeEnum::GROUP->value)
            ->where('cpr.scope_id', $groupId)
            ->exists()) {
            throw new DomainException(
                message: 'Resolve active group cash payment requests before archiving.',
                status: 409,
                codeKey: 'group.archive_has_active_cash_payments'
            );
        }
    }

    public function assertUserCanLeaveGroup(int $userId, int $groupId): void
    {
        if ($this->hasOpenObligations($userId, ScopeTypeEnum::GROUP, $groupId)) {
            throw new DomainException(
                message: 'Settle all open group obligations before leaving.',
                status: 409,
                codeKey: 'group.leave_has_open_obligations'
            );
        }

        if ($this->hasPendingFinancialApprovals($userId, ScopeTypeEnum::GROUP, $groupId)) {
            throw new DomainException(
                message: 'Resolve pending group financial approvals before leaving.',
                status: 409,
                codeKey: 'group.leave_has_pending_financial_approvals'
            );
        }
    }

    public function assertUserCanDeleteAccount(int $userId): void
    {
        if ($this->hasOpenObligations($userId)) {
            throw new DomainException(
                message: 'Settle all open obligations before deleting your account.',
                status: 409,
                codeKey: 'user.delete_has_open_obligations'
            );
        }

        if ($this->hasPendingFinancialApprovals($userId)) {
            throw new DomainException(
                message: 'Resolve pending financial approvals before deleting your account.',
                status: 409,
                codeKey: 'user.delete_has_pending_financial_approvals'
            );
        }

        if ($this->hasUnresolvedBorrowActivity($userId)) {
            throw new DomainException(
                message: 'Resolve all borrow requests and disbursements before deleting your account.',
                status: 409,
                codeKey: 'user.delete_has_unresolved_borrow_activity'
            );
        }
    }

    private function hasUnresolvedBorrowActivity(int $userId): bool
    {
        $terminalRequestStatuses = [
            BorrowRequestStatusEnum::REJECTED->value,
            BorrowRequestStatusEnum::SETTLED->value,
            BorrowRequestStatusEnum::CANCELLED->value,
        ];

        $hasUnresolvedRequest = DB::table('borrow_requests as br')
            ->whereNotIn('br.status', $terminalRequestStatuses)
            ->where(static function (Builder $query) use ($userId): void {
                $query->where('br.creator_id', $userId)
                    ->orWhere('br.borrower_id', $userId)
                    ->orWhere('br.lender_id', $userId);
            })
            ->exists();

        if ($hasUnresolvedRequest) {
            return true;
        }

        return DB::table('borrow_request_disbursements as brd')
            ->join('borrow_requests as br', 'br.id', '=', 'brd.borrow_request_id')
            ->whereNotIn('brd.status', [
                BorrowRequestDisbursementStatusEnum::SUCCEEDED->value,
                BorrowRequestDisbursementStatusEnum::FAILED->value,
                BorrowRequestDisbursementStatusEnum::CANCELLED->value,
            ])
            ->where(static function (Builder $query) use ($userId): void {
                $query->where('br.creator_id', $userId)
                    ->orWhere('br.borrower_id', $userId)
                    ->orWhere('br.lender_id', $userId)
                    ->orWhere('brd.started_by_user_id', $userId)
                    ->orWhere('brd.handed_over_by_user_id', $userId)
                    ->orWhere('brd.received_by_user_id', $userId);
            })
            ->exists();
    }

    private function hasOpenObligations(
        int $userId,
        ?ScopeTypeEnum $scopeType = null,
        ?int $scopeId = null,
    ): bool {
        return DB::table('obligations')
            ->where('status', ObligationStatusEnum::OPEN->value)
            ->where(static function (Builder $query) use ($userId): void {
                $query->where('creditor_id', $userId)
                    ->orWhere('debtor_id', $userId);
            })
            ->when($scopeType !== null, static fn (Builder $query) => $query->where('scope_type', $scopeType->value))
            ->when($scopeId !== null, static fn (Builder $query) => $query->where('scope_id', $scopeId))
            ->exists();
    }

    private function hasPendingFinancialApprovals(
        int $userId,
        ?ScopeTypeEnum $scopeType = null,
        ?int $scopeId = null,
    ): bool {
        return $this->hasPendingExpenseApprovals($userId, $scopeType, $scopeId)
            || $this->hasPendingDebtApprovals($userId, $scopeType, $scopeId)
            || $this->hasPendingCashPayments($userId, $scopeType, $scopeId)
            || $this->hasOpenCreatedExpenses($userId, $scopeType, $scopeId)
            || $this->hasOpenCreatedDebts($userId, $scopeType, $scopeId);
    }

    private function hasPendingExpenseApprovals(
        int $userId,
        ?ScopeTypeEnum $scopeType,
        ?int $scopeId,
    ): bool {
        return DB::table('expense_participants as ep')
            ->join('expenses as e', 'e.id', '=', 'ep.expense_id')
            ->where('ep.user_id', $userId)
            ->where('ep.status', ExpenseParticipantStatusEnum::PENDING->value)
            ->whereIn('e.status', [
                ExpenseStatusEnum::APPROVAL_PENDING->value,
                ExpenseStatusEnum::PARTIALLY_ACCEPTED->value,
            ])
            ->when($scopeType !== null, static fn (Builder $query) => $query->where('e.scope_type', $scopeType->value))
            ->when($scopeId !== null, static fn (Builder $query) => $query->where('e.scope_id', $scopeId))
            ->exists();
    }

    private function hasPendingDebtApprovals(
        int $userId,
        ?ScopeTypeEnum $scopeType,
        ?int $scopeId,
    ): bool {
        return DB::table('debt_participants as dp')
            ->join('debts as d', 'd.id', '=', 'dp.debt_id')
            ->where('dp.user_id', $userId)
            ->where('dp.status', DebtParticipantStatusEnum::PENDING->value)
            ->whereIn('d.status', [
                DebtStatusEnum::APPROVAL_PENDING->value,
                DebtStatusEnum::PARTIALLY_ACCEPTED->value,
            ])
            ->when($scopeType !== null, static fn (Builder $query) => $query->where('d.scope_type', $scopeType->value))
            ->when($scopeId !== null, static fn (Builder $query) => $query->where('d.scope_id', $scopeId))
            ->exists();
    }

    private function hasOpenCreatedExpenses(
        int $userId,
        ?ScopeTypeEnum $scopeType,
        ?int $scopeId,
    ): bool {
        return DB::table('expenses as e')
            ->where('e.creator_id', $userId)
            ->whereIn('e.status', [
                ExpenseStatusEnum::APPROVAL_PENDING->value,
                ExpenseStatusEnum::PARTIALLY_ACCEPTED->value,
            ])
            ->when($scopeType !== null, static fn (Builder $query) => $query->where('e.scope_type', $scopeType->value))
            ->when($scopeId !== null, static fn (Builder $query) => $query->where('e.scope_id', $scopeId))
            ->exists();
    }

    private function hasOpenCreatedDebts(
        int $userId,
        ?ScopeTypeEnum $scopeType,
        ?int $scopeId,
    ): bool {
        return DB::table('debts as d')
            ->where(static function (Builder $query) use ($userId): void {
                $query->where('d.creator_id', $userId)
                    ->orWhere('d.borrower_id', $userId);
            })
            ->whereIn('d.status', [
                DebtStatusEnum::APPROVAL_PENDING->value,
                DebtStatusEnum::PARTIALLY_ACCEPTED->value,
            ])
            ->when($scopeType !== null, static fn (Builder $query) => $query->where('d.scope_type', $scopeType->value))
            ->when($scopeId !== null, static fn (Builder $query) => $query->where('d.scope_id', $scopeId))
            ->exists();
    }

    private function hasPendingCashPayments(
        int $userId,
        ?ScopeTypeEnum $scopeType,
        ?int $scopeId,
    ): bool {
        $at = now();
        $query = DB::table('cash_payment_requests as cpr');
        ActiveCashPaymentRequestQuery::apply($query, $at);

        return $query
            ->where(static function (Builder $query) use ($userId): void {
                $query->where('cpr.payer_id', $userId)
                    ->orWhere('cpr.receiver_id', $userId);
            })
            ->when($scopeType !== null, static fn (Builder $query) => $query->where('cpr.scope_type', $scopeType->value))
            ->when($scopeId !== null, static fn (Builder $query) => $query->where('cpr.scope_id', $scopeId))
            ->exists();
    }
}
