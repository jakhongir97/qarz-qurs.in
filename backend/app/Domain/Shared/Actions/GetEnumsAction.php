<?php

declare(strict_types=1);

namespace App\Domain\Shared\Actions;

use App\Domain\BorrowRequests\Enums\BorrowRequestDisbursementMethodEnum;
use App\Domain\BorrowRequests\Enums\BorrowRequestDisbursementStatusEnum;
use App\Domain\BorrowRequests\Enums\BorrowRequestStatusEnum;
use App\Domain\Debts\Enums\DebtModeEnum;
use App\Domain\Debts\Enums\DebtParticipantStatusEnum;
use App\Domain\Debts\Enums\DebtStatusEnum;
use App\Domain\Expenses\Enums\ExpenseParticipantStatusEnum;
use App\Domain\Expenses\Enums\ExpenseStatusEnum;
use App\Domain\ExpenseBundles\Enums\ExpenseBundleStatusEnum;
use App\Domain\Groups\Enums\GroupMemberRoleEnum;
use App\Domain\Groups\Enums\GroupMemberStatusEnum;
use App\Domain\Groups\Enums\GroupStatusEnum;
use App\Domain\Identity\Enums\UserIdentificationStatusEnum;
use App\Domain\ObligationConsolidations\Actions\EnsureObligationConsolidationEnabledAction;
use App\Domain\ObligationConsolidations\Enums\ObligationConsolidationStatusEnum;
use App\Domain\Obligations\Enums\ObligationSourceTypeEnum;
use App\Domain\Obligations\Enums\ObligationStatusEnum;
use App\Domain\Payments\Actions\EnsurePaymentFeatureEnabledAction;
use App\Domain\Payments\Enums\CashPaymentRequestStatusEnum;
use App\Domain\Payments\Enums\PayModeEnum;
use App\Domain\Payments\Enums\PaymentMethodEnum;
use App\Domain\Shared\Enums\CurrencyCodeEnum;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Enums\SplitTypeEnum;
use App\Domain\Users\Enums\UserStatusEnum;

final class GetEnumsAction
{
    public function __construct(
        private readonly EnsurePaymentFeatureEnabledAction $paymentFeatureGate,
        private readonly EnsureObligationConsolidationEnabledAction $consolidationFeatureGate,
    ) {
    }

    public function execute(): array
    {
        $directPaymentsEnabled = $this->paymentFeatureGate->directPaymentsEnabled();

        return [
            'borrow_requests' => [
                'status' => BorrowRequestStatusEnum::toArray(),
                'disbursement_method' => BorrowRequestDisbursementMethodEnum::toArray(),
                'disbursement_status' => BorrowRequestDisbursementStatusEnum::toArray(),
            ],

            'debts' => [
                'mode' => DebtModeEnum::toArray(),
                'status' => DebtStatusEnum::toArray(),
                'participant_status' => DebtParticipantStatusEnum::toArray(),
            ],

            'expenses' => [
                'status' => ExpenseStatusEnum::toArray(),
                'participant_status' => ExpenseParticipantStatusEnum::toArray(),
            ],

            'expense_bundles' => [
                'status' => ExpenseBundleStatusEnum::toArray(),
            ],

            'shared' => [
                'currency_code' => CurrencyCodeEnum::toArray(),
                'split_type' => SplitTypeEnum::toArray(),
                'obligations' => [
                    'source_type' => ObligationSourceTypeEnum::toArray(),
                    'status' => ObligationStatusEnum::toArray(),
                ],
                'obligation_consolidations' => [
                    'status' => ObligationConsolidationStatusEnum::toArray(),
                ],
            ],

            'groups' => [
                'status' => GroupStatusEnum::toArray(),
                'member_role' => GroupMemberRoleEnum::toArray(),
                'member_status' => GroupMemberStatusEnum::toArray(),
            ],

            'users' => [
                'status' => UserStatusEnum::toArray(),
                'identification_status' => UserIdentificationStatusEnum::toArray(),
            ],

            'payments' => [
                'mode' => PayModeEnum::toArray(),
                'method' => PaymentMethodEnum::toArray(),
                'cash_request_status' => CashPaymentRequestStatusEnum::toArray(),
                'features' => [
                    'direct_enabled' => $directPaymentsEnabled,
                ],
            ],

            'features' => [
                'payments' => [
                    'direct_enabled' => $directPaymentsEnabled,
                    'cash_payment_recovery_enabled' => true,
                ],
                'obligation_consolidation' => [
                    'enabled' => $this->consolidationFeatureGate->enabled(),
                ],
                'activity_export' => [
                    'csv_enabled' => true,
                    'pdf_enabled' => false,
                ],
            ],

            'scope_type' => ScopeTypeEnum::toArray(),
        ];
    }
}
