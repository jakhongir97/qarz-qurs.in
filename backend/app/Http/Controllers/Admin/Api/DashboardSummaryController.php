<?php

declare(strict_types=1);

namespace App\Http\Controllers\Admin\Api;

use App\Domain\BorrowRequests\Enums\BorrowRequestStatusEnum;
use App\Domain\Debts\Enums\DebtStatusEnum;
use App\Domain\Expenses\Enums\ExpenseStatusEnum;
use App\Domain\ObligationConsolidations\Enums\ObligationConsolidationStatusEnum;
use App\Domain\Obligations\Enums\ObligationSourceTypeEnum;
use App\Domain\Obligations\Enums\ObligationStatusEnum;
use App\Domain\Payments\Enums\CashPaymentRequestStatusEnum;
use App\Domain\Users\Models\User;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

final class DashboardSummaryController extends Controller
{
    public function __invoke(): JsonResponse
    {
        return response()->json([
            'data' => [
                'users' => [
                    'total' => User::query()->count(),
                    'by_status' => $this->countBy('users', 'status'),
                    'by_identification_status' => $this->countBy('users', 'identification_status'),
                ],
                'obligations' => [
                    'open' => $this->countWhere('obligations', 'status', ObligationStatusEnum::OPEN->value),
                    'settled' => $this->countWhere('obligations', 'status', ObligationStatusEnum::SETTLED->value),
                    'closed' => $this->countWhere('obligations', 'status', ObligationStatusEnum::CLOSED->value),
                    'overdue_buckets' => $this->openObligationOverdueBuckets(),
                ],
                'cash_payments' => [
                    'pending' => $this->countWhere('cash_payment_requests', 'status', CashPaymentRequestStatusEnum::PENDING->value),
                    'disputed' => $this->countWhere('cash_payment_requests', 'status', CashPaymentRequestStatusEnum::DISPUTED->value),
                    'expired' => $this->countWhere('cash_payment_requests', 'status', CashPaymentRequestStatusEnum::EXPIRED->value),
                ],
                'approvals' => [
                    'debts_pending' => $this->countWhere('debts', 'status', DebtStatusEnum::APPROVAL_PENDING->value),
                    'debts_partially_accepted' => $this->countWhere('debts', 'status', DebtStatusEnum::PARTIALLY_ACCEPTED->value),
                    'debts_rejected' => $this->countWhere('debts', 'status', DebtStatusEnum::REJECTED->value),
                    'expenses_pending' => $this->countWhere('expenses', 'status', ExpenseStatusEnum::APPROVAL_PENDING->value),
                    'expenses_partially_accepted' => $this->countWhere('expenses', 'status', ExpenseStatusEnum::PARTIALLY_ACCEPTED->value),
                    'expenses_rejected' => $this->countWhere('expenses', 'status', ExpenseStatusEnum::REJECTED->value),
                ],
                'borrow_requests' => [
                    'pending' => $this->countWhere('borrow_requests', 'status', BorrowRequestStatusEnum::PENDING->value),
                    'disbursement_in_progress' => $this->countWhere('borrow_requests', 'status', BorrowRequestStatusEnum::DISBURSEMENT_IN_PROGRESS->value),
                    'disputed' => $this->countWhere('borrow_requests', 'status', BorrowRequestStatusEnum::DISPUTED->value),
                ],
                'consolidations' => [
                    'pending' => $this->countWhere('obligation_consolidation_proposals', 'status', ObligationConsolidationStatusEnum::PENDING->value),
                    'accepted' => $this->countWhere('obligation_consolidation_proposals', 'status', ObligationConsolidationStatusEnum::ACCEPTED->value),
                    'rejected' => $this->countWhere('obligation_consolidation_proposals', 'status', ObligationConsolidationStatusEnum::REJECTED->value),
                ],
                'system' => [
                    'ready_jobs' => $this->jobsCount('ready'),
                    'delayed_jobs' => $this->jobsCount('delayed'),
                    'reserved_jobs' => $this->jobsCount('reserved'),
                    'failed_jobs' => Schema::hasTable('failed_jobs') ? DB::table('failed_jobs')->count() : 0,
                    'activity_logs' => Schema::hasTable('activity_log') ? DB::table('activity_log')->count() : 0,
                    'generated_at' => now()->toIso8601String(),
                ],
            ],
        ]);
    }

    /**
     * @return array<string, int>
     */
    private function countBy(string $table, string $column): array
    {
        if (! Schema::hasTable($table)) {
            return [];
        }

        return DB::table($table)
            ->select($column, DB::raw('count(*) as aggregate'))
            ->groupBy($column)
            ->pluck('aggregate', $column)
            ->mapWithKeys(fn ($count, $key): array => [(string) $key => (int) $count])
            ->all();
    }

    private function countWhere(string $table, string $column, int $value): int
    {
        if (! Schema::hasTable($table)) {
            return 0;
        }

        return (int) DB::table($table)
            ->where($column, $value)
            ->count();
    }

    private function jobsCount(string $status): int
    {
        if (! Schema::hasTable('jobs')) {
            return 0;
        }

        $now = now()->timestamp;
        $query = DB::table('jobs');

        if ($status === 'ready') {
            $query->whereNull('reserved_at')->where('available_at', '<=', $now);
        } elseif ($status === 'delayed') {
            $query->whereNull('reserved_at')->where('available_at', '>', $now);
        } elseif ($status === 'reserved') {
            $query->whereNotNull('reserved_at');
        }

        return (int) $query->count();
    }

    /**
     * @return array{current:int,1_30:int,31_60:int,61_90:int,90_plus:int,unpaid_no_due_date:int}
     */
    private function openObligationOverdueBuckets(): array
    {
        $buckets = [
            'current' => 0,
            '1_30' => 0,
            '31_60' => 0,
            '61_90' => 0,
            '90_plus' => 0,
            'unpaid_no_due_date' => 0,
        ];

        if (! Schema::hasTable('obligations')) {
            return $buckets;
        }

        $rows = DB::table('obligations')
            ->leftJoin('debts', static function ($join): void {
                $join->on('debts.id', '=', 'obligations.source_id')
                    ->where('obligations.source_type', ObligationSourceTypeEnum::DEBT->value);
            })
            ->leftJoin('expenses', static function ($join): void {
                $join->on('expenses.id', '=', 'obligations.source_id')
                    ->where('obligations.source_type', ObligationSourceTypeEnum::EXPENSE->value);
            })
            ->leftJoin('obligation_consolidation_proposals', static function ($join): void {
                $join->on('obligation_consolidation_proposals.id', '=', 'obligations.source_id')
                    ->where('obligations.source_type', ObligationSourceTypeEnum::CONSOLIDATION->value);
            })
            ->where('obligations.status', ObligationStatusEnum::OPEN->value)
            ->selectRaw('coalesce(debts.due_date, expenses.due_date, obligation_consolidation_proposals.due_date) as due_date')
            ->get();

        $today = Carbon::today();

        foreach ($rows as $row) {
            if ($row->due_date === null) {
                $buckets['unpaid_no_due_date']++;

                continue;
            }

            $dueDate = Carbon::parse((string) $row->due_date)->startOfDay();
            if ($dueDate->greaterThanOrEqualTo($today)) {
                $buckets['current']++;

                continue;
            }

            $days = $dueDate->diffInDays($today);
            if ($days <= 30) {
                $buckets['1_30']++;
            } elseif ($days <= 60) {
                $buckets['31_60']++;
            } elseif ($days <= 90) {
                $buckets['61_90']++;
            } else {
                $buckets['90_plus']++;
            }
        }

        return $buckets;
    }
}
