<?php

use Illuminate\Foundation\Inspiring;
use Illuminate\Support\Facades\Artisan;
use Illuminate\Support\Facades\Schedule;

Schedule::command('model:prune', [
    '--model' => [\App\Domain\Contacts\Models\ContactInvite::class],
])->daily();

Artisan::command('inspire', function () {
    $this->comment(Inspiring::quote());
})->purpose('Display an inspiring quote');

Artisan::command('borrow-requests:expire-stale-cash-handovers {--hours= : Override timeout window in hours}', function (): int {
    $hoursOption = $this->option('hours');
    $timeoutHours = is_numeric($hoursOption)
        ? (int) $hoursOption
        : (int) config('borrow_requests.cash_handover_timeout_hours', 24);

    $result = app(\App\Domain\BorrowRequests\Actions\ExpireStaleCashHandoversAction::class)->execute($timeoutHours);

    $this->info('Expired stale cash handovers: ' . $result['expired_count']);

    return 0;
})->purpose('Move stale unconfirmed cash handovers into disputed status');

Schedule::command('borrow-requests:expire-stale-cash-handovers')
    ->everyFifteenMinutes()
    ->withoutOverlapping();

Artisan::command('cash-payments:expire-stale {--minutes= : Override the fallback lifetime for legacy rows without expires_at}', function (): int {
    $minutesOption = $this->option('minutes');
    $timeoutMinutes = is_numeric($minutesOption)
        ? (int) $minutesOption
        : (int) config('payments.cash_requests.expires_minutes', 1440);

    $expiredCount = app(\App\Domain\Payments\Actions\ExpireStaleCashPaymentRequestsAction::class)
        ->execute($timeoutMinutes);

    $this->info('Expired stale cash payment requests: ' . $expiredCount);

    return 0;
})->purpose('Expire unconfirmed cash payments and release their obligation reservations');

Schedule::command('cash-payments:expire-stale')
    ->everyFiveMinutes()
    ->withoutOverlapping();

Artisan::command('obligation-consolidations:expire-stale', function (): int {
    $result = app(\App\Domain\ObligationConsolidations\Actions\ExpireStaleObligationConsolidationProposalsAction::class)
        ->execute();

    $this->info('Expired stale obligation consolidation proposals: ' . $result['expired_count']);

    return 0;
})->purpose('Expire stale consolidation proposals and release their obligation reservations');

Schedule::command('obligation-consolidations:expire-stale')
    ->everyFifteenMinutes()
    ->withoutOverlapping();
