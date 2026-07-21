<?php

use App\Http\Controllers\Api\Auth\AuthLogoutController;
use App\Http\Controllers\Api\Auth\CompleteMyIdAuthController;
use App\Http\Controllers\Api\Auth\CreateMyIdSessionController;
use App\Http\Controllers\Api\Auth\RequestPhoneOtpController;
use App\Http\Controllers\Api\Auth\VerifyPhoneOtpController;
use App\Http\Controllers\Api\Activity\ExportActivityCsvController;
use App\Http\Controllers\Api\Contacts\InviteContactController;
use App\Http\Controllers\Api\Contacts\ListContactsController;
use App\Http\Controllers\Api\Contacts\SyncContactsController;
use App\Http\Controllers\Api\Enums\GetEnumsController;
use App\Http\Controllers\Api\GroupMembers\AddGroupMemberController;
use App\Http\Controllers\Api\GroupMembers\ListGroupMembersController;
use App\Http\Controllers\Api\Groups\ArchiveGroupController;
use App\Http\Controllers\Api\Groups\CreateGroupController;
use App\Http\Controllers\Api\Groups\Debts\CreateDebtController;
use App\Http\Controllers\Api\Groups\Debts\DecideDebtParticipantController;
use App\Http\Controllers\Api\Groups\Debts\DeleteDebtController;
use App\Http\Controllers\Api\Groups\Debts\FinalizeDebtController;
use App\Http\Controllers\Api\Groups\Debts\ListGroupDebtsController;
use App\Http\Controllers\Api\Groups\Debts\ShowDebtController;
use App\Http\Controllers\Api\Groups\ExpenseBundles\AddExpenseBundleItemsController;
use App\Http\Controllers\Api\Groups\ExpenseBundles\CreateExpenseBundleController;
use App\Http\Controllers\Api\Groups\ExpenseBundles\FinalizeExpenseBundleController;
use App\Http\Controllers\Api\Groups\ExpenseBundles\ListExpenseBundleObligationsController;
use App\Http\Controllers\Api\Groups\ExpenseBundles\ListGroupExpenseBundlesController;
use App\Http\Controllers\Api\Groups\ExpenseBundles\ShowExpenseBundleController;
use App\Http\Controllers\Api\Groups\Expenses\CloseExpenseController;
use App\Http\Controllers\Api\Groups\Expenses\CreateExpenseController;
use App\Http\Controllers\Api\Groups\Expenses\DecideExpenseParticipantController;
use App\Http\Controllers\Api\Groups\Expenses\DeleteExpenseController;
use App\Http\Controllers\Api\Groups\Expenses\FinalizeExpenseController;
use App\Http\Controllers\Api\Groups\Expenses\ListExpensePaymentsController;
use App\Http\Controllers\Api\Groups\Expenses\ListGroupExpensesController;
use App\Http\Controllers\Api\Groups\Expenses\ShowExpenseController;
use App\Http\Controllers\Api\Groups\LeaveGroupController;
use App\Http\Controllers\Api\Groups\ListGroupsController;
use App\Http\Controllers\Api\Groups\Payments\ExecuteGroupPayController;
use App\Http\Controllers\Api\Groups\Payments\PreviewGroupPayController;
use App\Http\Controllers\Api\Groups\ShowGroupController;
use App\Http\Controllers\Api\Invites\AcceptInviteController;
use App\Http\Controllers\Api\Legal\AcceptLegalDocumentsController;
use App\Http\Controllers\Api\Legal\ListRequiredLegalDocumentsController;
use App\Http\Controllers\Api\Pairs\BorrowRequests\CancelBorrowRequestDisbursementController;
use App\Http\Controllers\Api\Pairs\BorrowRequests\ConfirmBorrowRequestCashReceiptController;
use App\Http\Controllers\Api\Pairs\BorrowRequests\CreatePairBorrowRequestController;
use App\Http\Controllers\Api\Pairs\BorrowRequests\DecidePairBorrowRequestController;
use App\Http\Controllers\Api\Pairs\BorrowRequests\DisputeBorrowRequestCashReceiptController;
use App\Http\Controllers\Api\Pairs\BorrowRequests\ListPairBorrowRequestsController;
use App\Http\Controllers\Api\Pairs\BorrowRequests\MarkBorrowRequestCashHandedOverController;
use App\Http\Controllers\Api\Pairs\BorrowRequests\ShowPairBorrowRequestController;
use App\Http\Controllers\Api\Pairs\BorrowRequests\StartBorrowRequestDisbursementController;
use App\Http\Controllers\Api\Pairs\Debts\CreatePairDebtController;
use App\Http\Controllers\Api\Pairs\Debts\DecidePairDebtParticipantController;
use App\Http\Controllers\Api\Pairs\Debts\DeletePairDebtController;
use App\Http\Controllers\Api\Pairs\Debts\FinalizePairDebtController;
use App\Http\Controllers\Api\Pairs\Debts\ListPairDebtsController;
use App\Http\Controllers\Api\Pairs\Debts\ShowPairDebtController;
use App\Http\Controllers\Api\Pairs\Expenses\ClosePairExpenseController;
use App\Http\Controllers\Api\Pairs\Expenses\CreatePairExpenseController;
use App\Http\Controllers\Api\Pairs\Expenses\DecidePairExpenseParticipantController;
use App\Http\Controllers\Api\Pairs\Expenses\DeletePairExpenseController;
use App\Http\Controllers\Api\Pairs\Expenses\FinalizePairExpenseController;
use App\Http\Controllers\Api\Pairs\Expenses\ListPairExpensePaymentsController;
use App\Http\Controllers\Api\Pairs\Expenses\ListPairExpensesController;
use App\Http\Controllers\Api\Pairs\Expenses\ShowPairExpenseController;
use App\Http\Controllers\Api\Pairs\GetOrCreatePairController;
use App\Http\Controllers\Api\Pairs\GetPairDueController;
use App\Http\Controllers\Api\Pairs\GetPairHistoryController;
use App\Http\Controllers\Api\Pairs\ListPairsController;
use App\Http\Controllers\Api\Pairs\ObligationConsolidations\CreatePairObligationConsolidationController;
use App\Http\Controllers\Api\Pairs\ObligationConsolidations\DecidePairObligationConsolidationController;
use App\Http\Controllers\Api\Pairs\ObligationConsolidations\ListPairObligationConsolidationsController;
use App\Http\Controllers\Api\Pairs\ObligationConsolidations\PreviewPairObligationConsolidationController;
use App\Http\Controllers\Api\Pairs\ObligationConsolidations\ShowPairObligationConsolidationController;
use App\Http\Controllers\Api\Pairs\Payments\ExecutePairPayController;
use App\Http\Controllers\Api\Pairs\Payments\PreviewPairPayController;
use App\Http\Controllers\Api\Pairs\ShowPairController;
use App\Http\Controllers\Api\Payments\CashPaymentRequests\CancelCashPaymentRequestController;
use App\Http\Controllers\Api\Payments\CashPaymentRequests\ConfirmCashPaymentRequestController;
use App\Http\Controllers\Api\Payments\CashPaymentRequests\DisputeCashPaymentRequestController;
use App\Http\Controllers\Api\Payments\CashPaymentRequests\ListCashPaymentRequestsController;
use App\Http\Controllers\Api\Payments\ExecutePayController;
use App\Http\Controllers\Api\Payments\PreviewPayController;
use App\Http\Controllers\Api\User\DeleteAccountController;
use App\Http\Controllers\Api\User\ListCurrentUserBalanceItemsController;
use App\Http\Controllers\Api\User\MeController;
use App\Http\Controllers\Api\User\RegisterDeviceController;
use App\Http\Controllers\Api\User\UnregisterDeviceController;
use App\Http\Controllers\Api\User\UpdateUserNameController;
use App\Http\Controllers\Api\User\UsersListController;
use Illuminate\Support\Facades\Route;

Route::get('/legal/required', ListRequiredLegalDocumentsController::class)
    ->name('legal.required');
Route::post('/auth/phone/otp', RequestPhoneOtpController::class)
    ->middleware('throttle:otp-request')
    ->name('auth.phone.otp.request');
Route::post('/auth/phone/verify', VerifyPhoneOtpController::class)
    ->middleware('throttle:otp-verify')
    ->name('auth.phone.otp.verify');
Route::post('/auth/request-otp', RequestPhoneOtpController::class)
    ->middleware('throttle:otp-request')
    ->name('auth.request-otp');
Route::post('/auth/verify-otp', VerifyPhoneOtpController::class)
    ->middleware('throttle:otp-verify')
    ->name('auth.verify-otp');
Route::post('/auth/myid/session', CreateMyIdSessionController::class)
    ->middleware('throttle:myid-session')
    ->name('auth.myid.session');
Route::post('/auth/myid/verifications/{verification}/complete', CompleteMyIdAuthController::class)
    ->middleware('throttle:myid-complete')
    ->name('auth.myid.complete');

Route::middleware(['auth:sanctum', 'user.active', 'throttle:authenticated-api'])->group(function () {
    Route::post('/logout', AuthLogoutController::class)->name('auth.logout');
    Route::post('/invites/accept', AcceptInviteController::class)
        ->middleware('throttle:10,1')
        ->name('invites.accept');

    Route::get('/me', MeController::class)->name('auth.me');
    Route::post('/legal/acceptances', AcceptLegalDocumentsController::class)
        ->name('legal.acceptances.store');
    Route::delete('/me', DeleteAccountController::class)
        ->name('auth.me.delete');
    Route::get('/users', UsersListController::class)->name('auth.users.list');
    Route::put('/me/name', UpdateUserNameController::class)
        ->name('auth.me.update-name');
    Route::get('/me/balances', ListCurrentUserBalanceItemsController::class)
        ->name('auth.me.balances');
    Route::get('/me/cash-payment-requests', ListCashPaymentRequestsController::class)
        ->name('auth.me.cash-payment-requests');
    Route::post('/me/devices/register', RegisterDeviceController::class)
        ->name('auth.me.devices.register');
    Route::post('/me/devices/unregister', UnregisterDeviceController::class)
        ->name('auth.me.devices.unregister');

    Route::get('/enums', GetEnumsController::class);
    Route::get('/activity/export.csv', ExportActivityCsvController::class)
        ->name('activity.export.csv');

    Route::post('/contacts/sync', SyncContactsController::class)
        ->middleware('throttle:2,1,contacts-sync')
        ->name('contacts.sync');
    Route::get('/contacts', ListContactsController::class)
        ->name('contacts.index');

    Route::post('/contacts/invite', InviteContactController::class)
        ->middleware('throttle:10,1')
        ->name('contacts.invite');

    // Groups (MVP: no invites)
    Route::post('/groups', CreateGroupController::class)
        ->name('groups.store');
    Route::get('/groups', ListGroupsController::class)
        ->name('groups.index');
    Route::get('/groups/{group}', ShowGroupController::class)
        ->name('groups.show');
    Route::post('/groups/{group}/leave', LeaveGroupController::class)
        ->middleware('group.active')
        ->name('groups.leave');
    Route::post('/groups/{group}/archive', ArchiveGroupController::class)
        ->name('groups.archive');

    Route::scopeBindings()->prefix('/groups/{group}')->group(function () {
        Route::post('/members', AddGroupMemberController::class)
            ->middleware('group.active')
            ->name('groups.members.store');

        Route::get('/members', ListGroupMembersController::class)
            ->name('groups.members.index');
    });

    // Debt (group-scoped)
    Route::prefix('/groups/{group}')->group(function () {
        Route::post('/debts', CreateDebtController::class)
            ->middleware('group.active')
            ->name('groups.debts.store');

        Route::get('/debts', ListGroupDebtsController::class)->name('groups.debts.index');
        Route::get('/debts/{debt}', ShowDebtController::class)->name('groups.debts.show');
        Route::delete('/debts/{debt}', DeleteDebtController::class)
            ->middleware('group.active')
            ->name('groups.debts.destroy');

        Route::post('/debts/{debt}/finalize', FinalizeDebtController::class)
            ->middleware('group.active')
            ->name('groups.debts.finalize');
        Route::post('/debts/{debt}/participant-decision', DecideDebtParticipantController::class)
            ->middleware('group.active')
            ->name('groups.debts.participant-decision');
    });

    // Expenses (group-scoped)
    Route::scopeBindings()->prefix('/groups/{group}')->group(function () {
        Route::post('/expenses', CreateExpenseController::class)
            ->middleware('group.active')
            ->name('groups.expenses.store');

        Route::get('/expenses', ListGroupExpensesController::class)
            ->name('groups.expenses.index');

        Route::get('/expenses/{expense}', ShowExpenseController::class)
            ->name('groups.expenses.show');
        Route::delete('/expenses/{expense}', DeleteExpenseController::class)
            ->middleware('group.active')
            ->name('groups.expenses.destroy');

        Route::post('/expenses/{expense}/finalize', FinalizeExpenseController::class)
            ->middleware('group.active')
            ->name('groups.expenses.finalize');
        Route::post('/expenses/{expense}/participant-decision', DecideExpenseParticipantController::class)
            ->middleware('group.active')
            ->name('groups.expenses.participant-decision');

        Route::get('/expenses/{expense}/payments', ListExpensePaymentsController::class)
            ->name('groups.expenses.payments.index');

        // Expense Close
        Route::post('/expenses/{expense}/close', CloseExpenseController::class)
            ->middleware('group.active')
            ->name('groups.expenses.close');

        // Expense Bundles (combined expenses)
        Route::post('/expense-bundles', CreateExpenseBundleController::class)
            ->middleware('group.active')
            ->name('groups.expense-bundles.store');

        Route::get('/expense-bundles', ListGroupExpenseBundlesController::class)
            ->name('groups.expense-bundles.index');

        Route::get('/expense-bundles/{bundle}', ShowExpenseBundleController::class)
            ->name('groups.expense-bundles.show');

        Route::post('/expense-bundles/{bundle}/finalize', FinalizeExpenseBundleController::class)
            ->middleware('group.active')
            ->name('groups.expense-bundles.finalize');

        Route::get('/expense-bundles/{bundle}/obligations', ListExpenseBundleObligationsController::class)
            ->name('groups.expense-bundles.obligations.index');

        Route::post('/expense-bundles/{bundle}/items', AddExpenseBundleItemsController::class)
            ->middleware('group.active')
            ->name('groups.expense-bundles.items.store');
    });

    // Pairs (direct 1:1 space, like a chat thread)
    Route::post('/pairs/with/{user}', GetOrCreatePairController::class)
        ->name('pairs.with');

    Route::get('/pairs', ListPairsController::class)
        ->name('pairs.index');

    Route::prefix('/pairs/{pair}')->group(function () {
        Route::get('/', ShowPairController::class)->name('pairs.show');

        Route::get('/due', GetPairDueController::class)->name('pairs.due');

        Route::get('/history', GetPairHistoryController::class)->name('pairs.history');

        // Pair Expenses
        Route::post('/expenses', CreatePairExpenseController::class)
            ->name('pairs.expenses.store');

        Route::get('/expenses', ListPairExpensesController::class)
            ->name('pairs.expenses.index');

        Route::get('/expenses/{expense}', ShowPairExpenseController::class)
            ->name('pairs.expenses.show');
        Route::delete('/expenses/{expense}', DeletePairExpenseController::class)
            ->name('pairs.expenses.destroy');

        Route::post('/expenses/{expense}/finalize', FinalizePairExpenseController::class)
            ->name('pairs.expenses.finalize');
        Route::post('/expenses/{expense}/participant-decision', DecidePairExpenseParticipantController::class)
            ->name('pairs.expenses.participant-decision');
        Route::post('/expenses/{expense}/close', ClosePairExpenseController::class)
            ->name('pairs.expenses.close');

        // Pair Expense Payments list
        Route::get('/expenses/{expense}/payments', ListPairExpensePaymentsController::class)
            ->name('pairs.expenses.payments.index');

        // Pair Debts
        Route::post('/debts', CreatePairDebtController::class)
            ->name('pairs.debts.store');
        Route::delete('/debts/{debt}', DeletePairDebtController::class)
            ->name('pairs.debts.destroy');

        Route::post('/debts/{debt}/finalize', FinalizePairDebtController::class)
            ->name('pairs.debts.finalize');
        Route::post('/debts/{debt}/participant-decision', DecidePairDebtParticipantController::class)
            ->name('pairs.debts.participant-decision');

        Route::get('/debts', ListPairDebtsController::class)
            ->name('pairs.debts.index');

        Route::get('/debts/{debt}', ShowPairDebtController::class)
            ->name('pairs.debts.show');

        // Pair Borrow Requests
        Route::post('/borrow-requests', CreatePairBorrowRequestController::class)
            ->name('pairs.borrow-requests.store');
        Route::get('/borrow-requests', ListPairBorrowRequestsController::class)
            ->name('pairs.borrow-requests.index');
        Route::get('/borrow-requests/{borrowRequest}', ShowPairBorrowRequestController::class)
            ->name('pairs.borrow-requests.show');
        Route::post('/borrow-requests/{borrowRequest}/decision', DecidePairBorrowRequestController::class)
            ->name('pairs.borrow-requests.decision');
        Route::post('/borrow-requests/{borrowRequest}/disbursements', StartBorrowRequestDisbursementController::class)
            ->name('pairs.borrow-requests.disbursements.store');
        Route::post('/borrow-requests/{borrowRequest}/disbursements/cancel', CancelBorrowRequestDisbursementController::class)
            ->name('pairs.borrow-requests.disbursements.cancel');
        Route::post('/borrow-requests/{borrowRequest}/cash/handover', MarkBorrowRequestCashHandedOverController::class)
            ->name('pairs.borrow-requests.cash.handover');
        Route::post('/borrow-requests/{borrowRequest}/cash/receipt', ConfirmBorrowRequestCashReceiptController::class)
            ->name('pairs.borrow-requests.cash.receipt');
        Route::post('/borrow-requests/{borrowRequest}/cash/dispute', DisputeBorrowRequestCashReceiptController::class)
            ->name('pairs.borrow-requests.cash.dispute');

        // Pair obligation consolidation proposals
        Route::get('/obligation-consolidations', ListPairObligationConsolidationsController::class)
            ->name('pairs.obligation-consolidations.index');
        Route::post('/obligation-consolidations/preview', PreviewPairObligationConsolidationController::class)
            ->name('pairs.obligation-consolidations.preview');
        Route::post('/obligation-consolidations', CreatePairObligationConsolidationController::class)
            ->name('pairs.obligation-consolidations.store');
        Route::get('/obligation-consolidations/{proposal}', ShowPairObligationConsolidationController::class)
            ->name('pairs.obligation-consolidations.show');
        Route::post('/obligation-consolidations/{proposal}/decision', DecidePairObligationConsolidationController::class)
            ->name('pairs.obligation-consolidations.decision');
    });

    // Group payments
    Route::prefix('groups/{group}')->group(function () {
        Route::post('/pay/preview', PreviewGroupPayController::class)->name('groups.pay.preview');
        Route::post('/pay', ExecuteGroupPayController::class)
            ->middleware('group.active')
            ->name('groups.pay.execute');
    });

    // Pair payments
    Route::prefix('pairs/{pair}')->group(function () {
        Route::post('/pay/preview', PreviewPairPayController::class)->name('pairs.pay.preview');
        Route::post('/pay', ExecutePairPayController::class)->name('pairs.pay.execute');
    });

    // Unified payments (Group + Pair)
    Route::post('/pay/preview', PreviewPayController::class)
        ->name('pay.preview');
    Route::post('/pay', ExecutePayController::class)
        ->middleware('group.active')
        ->name('pay.execute');
    Route::post('/cash-payment-requests/{cashPaymentRequest}/confirm', ConfirmCashPaymentRequestController::class)
        ->name('cash-payment-requests.confirm');
    Route::post('/cash-payment-requests/{cashPaymentRequest}/cancel', CancelCashPaymentRequestController::class)
        ->name('cash-payment-requests.cancel');
    Route::post('/cash-payment-requests/{cashPaymentRequest}/dispute', DisputeCashPaymentRequestController::class)
        ->name('cash-payment-requests.dispute');

});
