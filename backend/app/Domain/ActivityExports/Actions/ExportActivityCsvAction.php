<?php

declare(strict_types=1);

namespace App\Domain\ActivityExports\Actions;

use App\Domain\Groups\Enums\GroupMemberStatusEnum;
use App\Domain\Obligations\Enums\ObligationSourceTypeEnum;
use App\Domain\Obligations\Enums\ObligationStatusEnum;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use Illuminate\Database\Query\Builder;
use Illuminate\Support\Facades\DB;
use RuntimeException;

final class ExportActivityCsvAction
{
    /**
     * @param array{
     *     context_type?: 'pair'|'group'|'bundle'|null,
     *     context_id?: int|null,
     *     date_from?: string|null,
     *     date_to?: string|null
     * } $filters
     */
    public function execute(int $userId, array $filters): void
    {
        $stream = fopen('php://output', 'wb');
        if ($stream === false) {
            throw new RuntimeException('Unable to open the CSV output stream.');
        }

        $this->writeRow($stream, [
            'obligation_id',
            'created_at',
            'direction',
            'counterparty',
            'scope_type',
            'scope_id',
            'scope_title',
            'source_type',
            'source_id',
            'source_title',
            'amount',
            'paid',
            'remaining',
            'currency',
            'status',
            'settled_at',
        ]);

        foreach ($this->activityQuery($userId, $filters)->cursor() as $row) {
            $actorOwes = (int) $row->debtor_id === $userId;
            $counterparty = $actorOwes
                ? $this->displayName($row->creditor_first_name, $row->creditor_last_name)
                : $this->displayName($row->debtor_first_name, $row->debtor_last_name);
            $scopeType = ScopeTypeEnum::tryFrom((int) $row->scope_type);
            $sourceType = ObligationSourceTypeEnum::tryFrom((int) $row->source_type);
            $status = ObligationStatusEnum::tryFrom((int) $row->status);
            $sourceTitle = match ($sourceType) {
                ObligationSourceTypeEnum::DEBT => $row->debt_title,
                ObligationSourceTypeEnum::EXPENSE => $row->expense_title,
                ObligationSourceTypeEnum::EXPENSE_BUNDLE => $row->bundle_title,
                ObligationSourceTypeEnum::BORROW_REQUEST => $row->borrow_request_title,
                ObligationSourceTypeEnum::CONSOLIDATION => $row->consolidation_title,
                null => null,
            };
            $paidMinor = min((int) $row->paid_minor, (int) $row->amount_minor);

            $this->writeRow($stream, [
                (int) $row->obligation_id,
                (string) $row->created_at,
                $actorOwes ? 'pay' : 'receive',
                $this->safeText($counterparty),
                strtolower($scopeType?->name ?? 'unknown'),
                (int) $row->scope_id,
                $this->safeText($scopeType === ScopeTypeEnum::GROUP ? $row->group_title : $counterparty),
                strtolower($sourceType?->name ?? 'unknown'),
                (int) $row->source_id,
                $this->safeText($sourceTitle),
                $this->fromMinor((int) $row->amount_minor),
                $this->fromMinor($paidMinor),
                $this->fromMinor(max((int) $row->amount_minor - $paidMinor, 0)),
                strtoupper((string) $row->currency_code),
                strtolower($status?->name ?? 'unknown'),
                $row->settled_at === null ? '' : (string) $row->settled_at,
            ]);
        }

        fclose($stream);
    }

    /**
     * @param array{context_type?: string|null, context_id?: int|null} $filters
     */
    public function ensureContextIsAccessible(int $userId, array $filters): void
    {
        $contextType = $filters['context_type'] ?? null;
        $contextId = isset($filters['context_id']) ? (int) $filters['context_id'] : null;

        if ($contextType !== null && $contextId !== null) {
            abort_unless($this->contextIsAccessible($contextType, $contextId, $userId), 404);
        }
    }

    /**
     * @param array<string, mixed> $filters
     */
    private function activityQuery(int $userId, array $filters): Builder
    {
        $paid = DB::table('obligation_payment_allocations')
            ->selectRaw('obligation_id, COALESCE(SUM(amount), 0) as paid_minor')
            ->groupBy('obligation_id');

        $query = DB::table('obligations as o')
            ->leftJoinSub($paid, 'payments', static fn ($join) => $join->on('payments.obligation_id', '=', 'o.id'))
            ->leftJoin('users as debtor', 'debtor.id', '=', 'o.debtor_id')
            ->leftJoin('users as creditor', 'creditor.id', '=', 'o.creditor_id')
            ->leftJoin('groups as groups', static function ($join): void {
                $join->on('groups.id', '=', 'o.scope_id')
                    ->where('o.scope_type', ScopeTypeEnum::GROUP->value);
            })
            ->leftJoin('debts as debts', static function ($join): void {
                $join->on('debts.id', '=', 'o.source_id')
                    ->on('debts.scope_type', '=', 'o.scope_type')
                    ->on('debts.scope_id', '=', 'o.scope_id')
                    ->where('o.source_type', ObligationSourceTypeEnum::DEBT->value);
            })
            ->leftJoin('expenses as expenses', static function ($join): void {
                $join->on('expenses.id', '=', 'o.source_id')
                    ->on('expenses.scope_type', '=', 'o.scope_type')
                    ->on('expenses.scope_id', '=', 'o.scope_id')
                    ->where('o.source_type', ObligationSourceTypeEnum::EXPENSE->value);
            })
            ->leftJoin('expense_bundles as bundles', static function ($join): void {
                $join->on('bundles.id', '=', 'o.source_id')
                    ->on('bundles.group_id', '=', 'o.scope_id')
                    ->where('o.scope_type', ScopeTypeEnum::GROUP->value)
                    ->where('o.source_type', ObligationSourceTypeEnum::EXPENSE_BUNDLE->value);
            })
            ->leftJoin('borrow_requests as borrow_requests', static function ($join): void {
                $join->on('borrow_requests.id', '=', 'o.source_id')
                    ->on('borrow_requests.pair_id', '=', 'o.scope_id')
                    ->where('o.scope_type', ScopeTypeEnum::PAIR->value)
                    ->where('o.source_type', ObligationSourceTypeEnum::BORROW_REQUEST->value);
            })
            ->leftJoin('obligation_consolidation_proposals as consolidations', static function ($join): void {
                $join->on('consolidations.id', '=', 'o.source_id')
                    ->on('consolidations.pair_id', '=', 'o.scope_id')
                    ->where('o.scope_type', ScopeTypeEnum::PAIR->value)
                    ->where('o.source_type', ObligationSourceTypeEnum::CONSOLIDATION->value);
            })
            ->where(static function (Builder $query) use ($userId): void {
                $query->where('o.debtor_id', $userId)
                    ->orWhere('o.creditor_id', $userId);
            });

        $contextType = $filters['context_type'] ?? null;
        $contextId = isset($filters['context_id']) ? (int) $filters['context_id'] : null;
        if ($contextType === 'pair' && $contextId !== null) {
            $query->where('o.scope_type', ScopeTypeEnum::PAIR->value)
                ->where('o.scope_id', $contextId);
        } elseif ($contextType === 'group' && $contextId !== null) {
            $query->where('o.scope_type', ScopeTypeEnum::GROUP->value)
                ->where('o.scope_id', $contextId);
        } elseif ($contextType === 'bundle' && $contextId !== null) {
            $query->where('o.scope_type', ScopeTypeEnum::GROUP->value)
                ->where('o.source_type', ObligationSourceTypeEnum::EXPENSE_BUNDLE->value)
                ->where('o.source_id', $contextId)
                ->whereExists(static function (Builder $query) use ($contextId): void {
                    $query->from('expense_bundles as context_bundle')
                        ->where('context_bundle.id', $contextId)
                        ->whereColumn('context_bundle.group_id', 'o.scope_id');
                });
        }

        if (! empty($filters['date_from'])) {
            $query->whereDate('o.created_at', '>=', (string) $filters['date_from']);
        }
        if (! empty($filters['date_to'])) {
            $query->whereDate('o.created_at', '<=', (string) $filters['date_to']);
        }

        return $query
            ->orderByDesc('o.created_at')
            ->orderByDesc('o.id')
            ->select([
                'o.id as obligation_id',
                'o.scope_type',
                'o.scope_id',
                'o.source_type',
                'o.source_id',
                'o.creditor_id',
                'o.debtor_id',
                'o.amount as amount_minor',
                'o.currency_code',
                'o.status',
                'o.settled_at',
                'o.created_at',
                'debtor.first_name as debtor_first_name',
                'debtor.last_name as debtor_last_name',
                'creditor.first_name as creditor_first_name',
                'creditor.last_name as creditor_last_name',
                'groups.title as group_title',
                'debts.title as debt_title',
                'expenses.title as expense_title',
                'bundles.title as bundle_title',
                'borrow_requests.title as borrow_request_title',
                'consolidations.title as consolidation_title',
            ])
            ->selectRaw('COALESCE(payments.paid_minor, 0) as paid_minor');
    }

    private function contextIsAccessible(string $type, int $id, int $userId): bool
    {
        return match ($type) {
            'pair' => DB::table('pairs')
                ->where('id', $id)
                ->where(static function (Builder $query) use ($userId): void {
                    $query->where('user_min_id', $userId)
                        ->orWhere('user_max_id', $userId);
                })
                ->exists(),
            'group' => $this->activeGroupMembershipQuery($id, $userId)->exists(),
            'bundle' => DB::table('expense_bundles as bundles')
                ->join('group_members as members', 'members.group_id', '=', 'bundles.group_id')
                ->where('bundles.id', $id)
                ->where('members.user_id', $userId)
                ->where('members.status', GroupMemberStatusEnum::ACTIVE->value)
                ->exists(),
            default => false,
        };
    }

    private function activeGroupMembershipQuery(int $groupId, int $userId): Builder
    {
        return DB::table('groups')
            ->join('group_members as members', 'members.group_id', '=', 'groups.id')
            ->where('groups.id', $groupId)
            ->where('members.user_id', $userId)
            ->where('members.status', GroupMemberStatusEnum::ACTIVE->value);
    }

    private function displayName(?string $firstName, ?string $lastName): string
    {
        $name = trim(trim((string) $firstName).' '.trim((string) $lastName));

        return $name === '' ? 'Qarz Qurs user' : $name;
    }

    private function safeText(?string $value): string
    {
        $value ??= '';

        return preg_match('/^[\x00-\x20]*[=+\-@]/', $value) === 1 ? "'".$value : $value;
    }

    private function fromMinor(int $amount): string
    {
        return intdiv($amount, 100).'.'.str_pad((string) ($amount % 100), 2, '0', STR_PAD_LEFT);
    }

    /**
     * @param resource $stream
     * @param list<int|string> $values
     */
    private function writeRow($stream, array $values): void
    {
        if (fputcsv($stream, $values, ',', '"', '', "\r\n") === false) {
            throw new RuntimeException('Unable to write the CSV export.');
        }
    }
}
