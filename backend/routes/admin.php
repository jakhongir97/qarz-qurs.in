<?php

use App\Http\Controllers\Admin\Api\ActivateLegalDocumentController;
use App\Http\Controllers\Admin\Api\AdminMeController;
use App\Http\Controllers\Admin\Api\DashboardSummaryController;
use App\Http\Controllers\Admin\Api\DeactivateLegalDocumentController;
use App\Http\Controllers\Admin\Api\DownloadLegalDocumentVersionController;
use App\Http\Controllers\Admin\Api\FreshDatabaseController;
use App\Http\Controllers\Admin\Api\ListAuditLogsController;
use App\Http\Controllers\Admin\Api\ListFeatureFlagsController;
use App\Http\Controllers\Admin\Api\ListLegalDocumentsController;
use App\Http\Controllers\Admin\Api\ListLogFilesController;
use App\Http\Controllers\Admin\Api\ListOverdueObligationsController;
use App\Http\Controllers\Admin\Api\ListUsersController as AdminListUsersController;
use App\Http\Controllers\Admin\Api\ShowLogFileController;
use App\Http\Controllers\Admin\Api\ShowUserController as AdminShowUserController;
use App\Http\Controllers\Admin\Api\StoreLegalDocumentController;
use App\Http\Controllers\Admin\Api\UpdateAccountPasswordController;
use App\Http\Controllers\Admin\Api\UpdateFeatureFlagController;
use App\Http\Controllers\Admin\Api\UpdateUserStatusController;
use App\Http\Controllers\Admin\Auth\AdminLoginController;
use App\Http\Controllers\Admin\Auth\AdminLogoutController;
use App\Http\Controllers\Admin\Auth\ShowAdminLoginController;
use App\Http\Controllers\Admin\DashboardController;
use App\Http\Middleware\SetAdminLocale;
use App\Http\Middleware\EnsureActiveAdminUser;
use Illuminate\Support\Facades\Route;

Route::middleware(SetAdminLocale::class)->group(function (): void {
    Route::middleware('guest')->group(function (): void {
        Route::get('/login', ShowAdminLoginController::class)->name('admin.login');
        Route::post('/login', AdminLoginController::class)->name('admin.login.store');
    });

    Route::post('/logout', AdminLogoutController::class)
        ->middleware('auth')
        ->name('admin.logout');

    Route::middleware(['auth', EnsureActiveAdminUser::class, 'can:admin.dashboard.view'])
        ->name('admin.')
        ->group(function (): void {
            Route::get('/', DashboardController::class)->name('dashboard');

            Route::prefix('/api')->name('api.')->group(function (): void {
                Route::get('/me', AdminMeController::class)->name('me');
                Route::put('/account/password', UpdateAccountPasswordController::class)->name('account.password.update');
                Route::get('/dashboard/summary', DashboardSummaryController::class)->name('dashboard.summary');
                Route::post('/database/fresh', FreshDatabaseController::class)
                    ->middleware('can:admin.database.fresh')
                    ->name('database.fresh');
                Route::get('/overdue-obligations', ListOverdueObligationsController::class)
                    ->middleware('can:admin.obligations.view')
                    ->name('overdue-obligations.index');
                Route::get('/legal-documents', ListLegalDocumentsController::class)
                    ->middleware('can:admin.legal_documents.view')
                    ->name('legal-documents.index');
                Route::post('/legal-documents', StoreLegalDocumentController::class)
                    ->middleware('can:admin.legal_documents.update')
                    ->name('legal-documents.store');
                Route::put('/legal-documents/{legalDocument}/activate', ActivateLegalDocumentController::class)
                    ->middleware('can:admin.legal_documents.update')
                    ->name('legal-documents.activate');
                Route::put('/legal-documents/{legalDocument}/deactivate', DeactivateLegalDocumentController::class)
                    ->middleware('can:admin.legal_documents.update')
                    ->name('legal-documents.deactivate');
                Route::get('/legal-documents/{legalDocumentVersion}/download', DownloadLegalDocumentVersionController::class)
                    ->middleware('can:admin.legal_documents.view')
                    ->name('legal-documents.download');

                Route::get('/users', AdminListUsersController::class)
                    ->middleware('can:admin.users.view')
                    ->name('users.index');
                Route::get('/users/{user}', AdminShowUserController::class)
                    ->middleware('can:admin.users.view')
                    ->name('users.show');
                Route::put('/users/{user}/status', UpdateUserStatusController::class)
                    ->middleware('can:admin.users.status.update')
                    ->name('users.status.update');

                Route::get('/feature-flags', ListFeatureFlagsController::class)
                    ->middleware('can:admin.feature_flags.view')
                    ->name('feature-flags.index');
                Route::put('/feature-flags/{featureFlag}', UpdateFeatureFlagController::class)
                    ->middleware('can:admin.feature_flags.update')
                    ->name('feature-flags.update');

                Route::get('/logs/files', ListLogFilesController::class)
                    ->middleware('can:admin.logs.view')
                    ->name('logs.files.index');
                Route::get('/logs/files/{file}', ShowLogFileController::class)
                    ->middleware('can:admin.logs.view')
                    ->name('logs.files.show');

                Route::get('/audit-logs', ListAuditLogsController::class)
                    ->middleware('can:admin.audit_logs.view')
                    ->name('audit-logs.index');
            });
        });
});
