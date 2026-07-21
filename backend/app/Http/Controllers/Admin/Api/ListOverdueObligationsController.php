<?php

declare(strict_types=1);

namespace App\Http\Controllers\Admin\Api;

use App\Domain\Obligations\Enums\ObligationSourceTypeEnum;
use App\Domain\Obligations\Enums\ObligationStatusEnum;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Support\Money;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;
use Illuminate\Validation\Rule;

final class ListOverdueObligationsController extends Controller
{
    public function __invoke(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'bucket' => ['required', 'string', Rule::in(['1_30', '31_60', '61_90', '90_plus'])],
            'limit' => ['nullable', 'integer', 'min:1', 'max:100'],
        ]);

        if (! Schema::hasTable('obligations')) {
            return response()->json(['data' => []]);
        }

        $dueDateExpression = 'coalesce(debts.due_date, expenses.due_date, obligation_consolidation_proposals.due_date)';
        $paidSubquery = DB::table('obligation_payment_allocations')
            ->selectRaw('obligation_id, coalesce(sum(amount), 0) as amount_paid')
            ->groupBy('obligation_id');

        $query = DB::table('obligations')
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
            ->leftJoinSub($paidSubquery, 'allocation_totals', static function ($join): void {
                $join->on('allocation_totals.obligation_id', '=', 'obligations.id');
            })
            ->join('users as debtors', 'debtors.id', '=', 'obligations.debtor_id')
            ->join('users as creditors', 'creditors.id', '=', 'obligations.creditor_id')
            ->where('obligations.status', ObligationStatusEnum::OPEN->value);

        $this->applyBucketFilter($query, (string) $validated['bucket'], $dueDateExpression);

        $rows = $query
            ->select([
                'obligations.id',
                'obligations.scope_type',
                'obligations.scope_id',
                'obligations.source_type',
                'obligations.source_id',
                'obligations.amount',
                'obligations.currency_code',
                'debts.title as debt_title',
                'debts.period as debt_period',
                'expenses.title as expense_title',
                'expenses.period as expense_period',
                'obligation_consolidation_proposals.title as consolidation_title',
                'obligation_consolidation_proposals.period as consolidation_period',
                'debtors.id as debtor_id',
                'debtors.first_name as debtor_first_name',
                'debtors.last_name as debtor_last_name',
                'debtors.phone as debtor_phone',
                'creditors.id as creditor_id',
                'creditors.first_name as creditor_first_name',
                'creditors.last_name as creditor_last_name',
                'creditors.phone as creditor_phone',
            ])
            ->selectRaw($dueDateExpression.' as due_date')
            ->selectRaw('coalesce(allocation_totals.amount_paid, 0) as amount_paid')
            ->orderByRaw($dueDateExpression.' asc')
            ->orderBy('obligations.id')
            ->limit((int) ($validated['limit'] ?? 50))
            ->get();

        return response()->json([
            'data' => $rows->map(fn ($row): array => $this->formatRow($row))->values(),
        ]);
    }

    private function applyBucketFilter($query, string $bucket, string $dueDateExpression): void
    {
        $today = Carbon::today();

        match ($bucket) {
            '1_30' => $query->whereRaw($dueDateExpression.' between ? and ?', [
                $today->copy()->subDays(30)->toDateString(),
                $today->copy()->subDay()->toDateString(),
            ]),
            '31_60' => $query->whereRaw($dueDateExpression.' between ? and ?', [
                $today->copy()->subDays(60)->toDateString(),
                $today->copy()->subDays(31)->toDateString(),
            ]),
            '61_90' => $query->whereRaw($dueDateExpression.' between ? and ?', [
                $today->copy()->subDays(90)->toDateString(),
                $today->copy()->subDays(61)->toDateString(),
            ]),
            '90_plus' => $query->whereRaw($dueDateExpression.' <= ?', [
                $today->copy()->subDays(91)->toDateString(),
            ]),
        };
    }

    /**
     * @return array<string, mixed>
     */
    private function formatRow(object $row): array
    {
        $sourceType = ObligationSourceTypeEnum::tryFrom((int) $row->source_type);
        $scopeType = ScopeTypeEnum::tryFrom((int) $row->scope_type);
        $amountMinor = (int) $row->amount;
        $amountPaidMinor = (int) $row->amount_paid;
        $remainingMinor = max($amountMinor - $amountPaidMinor, 0);
        $dueDate = Carbon::parse((string) $row->due_date)->startOfDay();

        return [
            'id' => (int) $row->id,
            'scope_type' => [
                'value' => (int) $row->scope_type,
                'label' => $scopeType?->label() ?? 'Unknown',
            ],
            'scope_id' => (int) $row->scope_id,
            'source_type' => [
                'value' => (int) $row->source_type,
                'key' => $sourceType === null ? 'unknown' : strtolower($sourceType->name),
                'label' => $sourceType?->label() ?? 'Unknown',
            ],
            'source_id' => (int) $row->source_id,
            'source_title' => $this->sourceTitle($row, $sourceType),
            'source_period' => $row->debt_period ?? $row->expense_period ?? $row->consolidation_period,
            'debtor' => $this->userPayload($row, 'debtor'),
            'creditor' => $this->userPayload($row, 'creditor'),
            'currency_code' => (string) $row->currency_code,
            'amount' => Money::fromMinor($amountMinor),
            'amount_minor' => $amountMinor,
            'amount_paid' => Money::fromMinor($amountPaidMinor),
            'amount_paid_minor' => $amountPaidMinor,
            'remaining_amount' => Money::fromMinor($remainingMinor),
            'remaining_amount_minor' => $remainingMinor,
            'due_date' => $dueDate->toDateString(),
            'days_overdue' => (int) $dueDate->diffInDays(Carbon::today()),
        ];
    }

    private function sourceTitle(object $row, ?ObligationSourceTypeEnum $sourceType): string
    {
        $title = $row->debt_title ?? $row->expense_title ?? $row->consolidation_title;

        if (is_string($title) && trim($title) !== '') {
            return $title;
        }

        return ($sourceType?->label() ?? 'Obligation').' #'.$row->source_id;
    }

    /**
     * @return array{id:int,name:string,phone:?string}
     */
    private function userPayload(object $row, string $prefix): array
    {
        $id = (int) $row->{$prefix.'_id'};
        $name = trim((string) $row->{$prefix.'_first_name'}.' '.(string) $row->{$prefix.'_last_name'});
        $phone = $row->{$prefix.'_phone'} === null ? null : (string) $row->{$prefix.'_phone'};

        return [
            'id' => $id,
            'name' => $name !== '' ? $name : ($phone ?? 'User #'.$id),
            'phone' => $phone,
        ];
    }
}
