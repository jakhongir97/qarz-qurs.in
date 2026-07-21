<?php

declare(strict_types=1);

namespace App\Domain\Pairs\Actions;

use App\Domain\BorrowRequests\Actions\BuildBorrowRequestDataAction;
use App\Domain\BorrowRequests\Models\BorrowRequest;
use App\Domain\Debts\Models\Debt;
use App\Domain\Expenses\Models\Expense;
use App\Domain\ObligationConsolidations\Models\ObligationConsolidationProposal;
use App\Domain\Obligations\Support\OverdueBucket;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Payments\Models\CashPaymentRequest;
use App\Domain\Payments\Support\CashPaymentRequestFormatter;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;
use App\Domain\Shared\Support\Money;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Support\Carbon;
use Illuminate\Support\Collection;

final readonly class GetPairHistoryAction
{
    private const DEFAULT_LIMIT = 50;

    private const MAX_LIMIT = 100;

    private const MAX_DATABASE_TIMESTAMP = 253402300799;

    public function __construct(
        private BuildBorrowRequestDataAction $buildBorrowRequestData,
    ) {}

    /**
     * @return array{data:array<int,array<string,mixed>>,pagination:array<string,mixed>}
     */
    public function execute(Pair $pair, int $actorId, ?int $limit = null, ?string $cursor = null): array
    {
        if (! $pair->hasUser($actorId)) {
            throw new DomainException(
                message: 'You are not a member of this pair.',
                status: 403,
                codeKey: 'pair.not_member'
            );
        }

        $limit = min(max($limit ?? self::DEFAULT_LIMIT, 1), self::MAX_LIMIT);
        $cursorData = $this->decodeCursor($cursor);
        $fallbackAt = now();
        $total = $this->total($pair);

        $items = $this->items($pair, $limit + 1, $cursorData, $fallbackAt)
            ->map(fn (array $item): array => [
                ...$item,
                '_sort_key' => $this->sortKey($item),
            ])
            ->sortByDesc('_sort_key')
            ->values();

        if ($cursorData !== null) {
            $items = $items
                ->filter(static fn (array $item): bool => strcmp(
                    (string) $item['_sort_key'],
                    $cursorData['sort_key'],
                ) < 0)
                ->values();
        }

        $page = $items->take($limit + 1)->values();
        $hasMore = $page->count() > $limit;
        $pageItemsWithKeys = $page->take($limit)->values();
        $lastItem = $pageItemsWithKeys->last();

        $pageItems = $pageItemsWithKeys
            ->map(static function (array $item): array {
                unset($item['_sort_key'], $item['_type_rank']);

                return $item;
            })
            ->values()
            ->all();

        return [
            'data' => $pageItems,
            'pagination' => [
                'limit' => $limit,
                'next_cursor' => $hasMore && is_array($lastItem)
                    ? $this->encodeCursor((string) $lastItem['_sort_key'])
                    : null,
                'has_more' => $hasMore,
                'total' => $total,
            ],
        ];
    }

    /**
     * @param  array{sort_key:string,timestamp:int,type_rank:int,id:int}|null  $cursorData
     * @return Collection<int,array<string,mixed>>
     */
    private function items(Pair $pair, int $candidateLimit, ?array $cursorData, Carbon $fallbackAt): Collection
    {
        return collect()
            ->concat($this->expenseItems($pair, $candidateLimit, $cursorData, $fallbackAt))
            ->concat($this->debtItems($pair, $candidateLimit, $cursorData, $fallbackAt))
            ->concat($this->borrowRequestItems($pair, $candidateLimit, $cursorData, $fallbackAt))
            ->concat($this->consolidationItems($pair, $candidateLimit, $cursorData, $fallbackAt))
            ->concat($this->cashPaymentRequestItems($pair, $candidateLimit, $cursorData, $fallbackAt))
            ->values();
    }

    /**
     * @param  array{sort_key:string,timestamp:int,type_rank:int,id:int}|null  $cursorData
     * @return Collection<int,array<string,mixed>>
     */
    private function expenseItems(Pair $pair, int $candidateLimit, ?array $cursorData, Carbon $fallbackAt): Collection
    {
        $query = Expense::query()
            ->where('scope_type', ScopeTypeEnum::PAIR->value)
            ->where('scope_id', (int) $pair->id);

        return $this->boundedQuery(
            query: $query,
            eventExpression: 'COALESCE(expenses.updated_at, expenses.created_at, ?)',
            eventBindings: [$fallbackAt->toDateTimeString()],
            typeRank: 10,
            candidateLimit: $candidateLimit,
            cursorData: $cursorData,
        )
            ->get()
            ->map(fn (Expense $expense): array => [
                '_type_rank' => 10,
                'type' => 'expense',
                'id' => (int) $expense->id,
                'pair_id' => (int) $pair->id,
                'event_at' => $this->eventAt($expense->updated_at, $expense->created_at, null, $fallbackAt),
                'detail_url' => '/api/pairs/'.$pair->id.'/expenses/'.$expense->id,
                'title' => (string) $expense->title,
                'amount' => Money::fromMinor((int) $expense->planned_amount),
                'currency_code' => (string) $expense->currency_code->value,
                'status' => (int) $expense->status->value,
                'status_label' => $expense->status->label(),
                'creator_id' => (int) $expense->creator_id,
                'paid_by_user_id' => $expense->paid_by_user_id === null ? null : (int) $expense->paid_by_user_id,
                'period' => $expense->period,
                'due_date' => $expense->due_date?->toDateString(),
                'legalization_requested' => (bool) $expense->legalization_requested,
                'overdue' => OverdueBucket::fromDueDate($expense->due_date, $expense->settled_at !== null),
                'created_at' => $expense->created_at?->toIso8601String(),
                'updated_at' => $expense->updated_at?->toIso8601String(),
                'finalized_at' => $expense->finalized_at?->toIso8601String(),
                'settled_at' => $expense->settled_at?->toIso8601String(),
            ]);
    }

    /**
     * @param  array{sort_key:string,timestamp:int,type_rank:int,id:int}|null  $cursorData
     * @return Collection<int,array<string,mixed>>
     */
    private function debtItems(Pair $pair, int $candidateLimit, ?array $cursorData, Carbon $fallbackAt): Collection
    {
        $query = Debt::query()
            ->where('scope_type', ScopeTypeEnum::PAIR->value)
            ->where('scope_id', (int) $pair->id);

        return $this->boundedQuery(
            query: $query,
            eventExpression: 'COALESCE(debts.updated_at, debts.created_at, ?)',
            eventBindings: [$fallbackAt->toDateTimeString()],
            typeRank: 20,
            candidateLimit: $candidateLimit,
            cursorData: $cursorData,
        )
            ->get()
            ->map(fn (Debt $debt): array => [
                '_type_rank' => 20,
                'type' => 'debt',
                'id' => (int) $debt->id,
                'pair_id' => (int) $pair->id,
                'event_at' => $this->eventAt($debt->updated_at, $debt->created_at, null, $fallbackAt),
                'detail_url' => '/api/pairs/'.$pair->id.'/debts/'.$debt->id,
                'title' => (string) $debt->title,
                'amount' => $debt->finalized_amount === null ? null : (string) $debt->finalized_amount,
                'currency_code' => (string) $debt->currency_code->value,
                'status' => (int) $debt->status->value,
                'status_label' => $debt->status->label(),
                'creator_id' => (int) $debt->creator_id,
                'borrower_id' => (int) $debt->borrower_id,
                'mode' => (int) $debt->mode->value,
                'period' => $debt->period,
                'due_date' => $debt->due_date?->toDateString(),
                'legalization_requested' => (bool) $debt->legalization_requested,
                'overdue' => OverdueBucket::fromDueDate($debt->due_date, $debt->settled_at !== null),
                'created_at' => $debt->created_at?->toIso8601String(),
                'updated_at' => $debt->updated_at?->toIso8601String(),
                'finalized_at' => $debt->finalized_at?->toIso8601String(),
                'settled_at' => $debt->settled_at?->toIso8601String(),
            ]);
    }

    /**
     * @param  array{sort_key:string,timestamp:int,type_rank:int,id:int}|null  $cursorData
     * @return Collection<int,array<string,mixed>>
     */
    private function borrowRequestItems(Pair $pair, int $candidateLimit, ?array $cursorData, Carbon $fallbackAt): Collection
    {
        $query = BorrowRequest::query()
            ->with([
                'borrower:id,first_name,last_name',
                'lender:id,first_name,last_name',
            ])
            ->where('pair_id', (int) $pair->id);

        return $this->boundedQuery(
            query: $query,
            eventExpression: 'COALESCE(borrow_requests.updated_at, borrow_requests.created_at, ?)',
            eventBindings: [$fallbackAt->toDateTimeString()],
            typeRank: 30,
            candidateLimit: $candidateLimit,
            cursorData: $cursorData,
        )
            ->get()
            ->map(function (BorrowRequest $borrowRequest) use ($pair, $fallbackAt): array {
                $data = $this->buildBorrowRequestData->execute($borrowRequest, false);

                return [
                    '_type_rank' => 30,
                    'type' => 'borrow_request',
                    'id' => (int) $borrowRequest->id,
                    'pair_id' => (int) $pair->id,
                    'event_at' => $this->eventAt(
                        $borrowRequest->updated_at,
                        $borrowRequest->created_at,
                        null,
                        $fallbackAt,
                    ),
                    'detail_url' => '/api/pairs/'.$pair->id.'/borrow-requests/'.$borrowRequest->id,
                    ...$data,
                ];
            });
    }

    /**
     * @param  array{sort_key:string,timestamp:int,type_rank:int,id:int}|null  $cursorData
     * @return Collection<int,array<string,mixed>>
     */
    private function consolidationItems(Pair $pair, int $candidateLimit, ?array $cursorData, Carbon $fallbackAt): Collection
    {
        $query = ObligationConsolidationProposal::query()
            ->where('pair_id', (int) $pair->id);

        return $this->boundedQuery(
            query: $query,
            eventExpression: 'COALESCE(obligation_consolidation_proposals.updated_at, obligation_consolidation_proposals.created_at, ?)',
            eventBindings: [$fallbackAt->toDateTimeString()],
            typeRank: 40,
            candidateLimit: $candidateLimit,
            cursorData: $cursorData,
        )
            ->get()
            ->map(fn (ObligationConsolidationProposal $proposal): array => [
                '_type_rank' => 40,
                'type' => 'obligation_consolidation',
                'id' => (int) $proposal->id,
                'pair_id' => (int) $pair->id,
                'event_at' => $this->eventAt($proposal->updated_at, $proposal->created_at, null, $fallbackAt),
                'detail_url' => '/api/pairs/'.$pair->id.'/obligation-consolidations/'.$proposal->id,
                'requester_id' => (int) $proposal->requester_id,
                'reviewer_id' => (int) $proposal->reviewer_id,
                'debtor_id' => (int) $proposal->debtor_id,
                'creditor_id' => (int) $proposal->creditor_id,
                'status' => (int) $proposal->status->value,
                'status_label' => $proposal->status->label(),
                'title' => (string) $proposal->title,
                'period' => $proposal->period,
                'due_date' => $proposal->due_date?->toDateString(),
                'target_currency_code' => $proposal->target_currency_code->value,
                'target_amount' => Money::fromMinor((int) $proposal->target_amount),
                'target_amount_minor' => (int) $proposal->target_amount,
                'source_totals' => $proposal->source_totals,
                'acceptance_text' => (string) $proposal->acceptance_text,
                'accepted_by_user_id' => $proposal->accepted_by_user_id,
                'rejected_by_user_id' => $proposal->rejected_by_user_id,
                'applied_obligation_id' => $proposal->applied_obligation_id,
                'rejection_reason' => $proposal->rejection_reason,
                'accepted_at' => $proposal->accepted_at?->toIso8601String(),
                'rejected_at' => $proposal->rejected_at?->toIso8601String(),
                'created_at' => $proposal->created_at?->toIso8601String(),
                'updated_at' => $proposal->updated_at?->toIso8601String(),
            ]);
    }

    /**
     * @param  array{sort_key:string,timestamp:int,type_rank:int,id:int}|null  $cursorData
     * @return Collection<int,array<string,mixed>>
     */
    private function cashPaymentRequestItems(Pair $pair, int $candidateLimit, ?array $cursorData, Carbon $fallbackAt): Collection
    {
        $query = CashPaymentRequest::query()
            ->with('allocations.obligation')
            ->where('scope_type', ScopeTypeEnum::PAIR->value)
            ->where('scope_id', (int) $pair->id);

        return $this->boundedQuery(
            query: $query,
            eventExpression: 'COALESCE(cash_payment_requests.updated_at, cash_payment_requests.created_at, cash_payment_requests.requested_at, ?)',
            eventBindings: [$fallbackAt->toDateTimeString()],
            typeRank: 50,
            candidateLimit: $candidateLimit,
            cursorData: $cursorData,
        )
            ->get()
            ->map(fn (CashPaymentRequest $request): array => [
                '_type_rank' => 50,
                'type' => 'cash_payment_request',
                'id' => (int) $request->id,
                'pair_id' => (int) $pair->id,
                'event_at' => $this->eventAt(
                    $request->updated_at,
                    $request->created_at,
                    $request->requested_at,
                    $fallbackAt,
                ),
                'detail_url' => null,
                ...CashPaymentRequestFormatter::format($request),
            ]);
    }

    /**
     * @param  Builder<\Illuminate\Database\Eloquent\Model>  $query
     * @param  array<int,mixed>  $eventBindings
     * @param  array{sort_key:string,timestamp:int,type_rank:int,id:int}|null  $cursorData
     * @return Builder<\Illuminate\Database\Eloquent\Model>
     */
    private function boundedQuery(
        Builder $query,
        string $eventExpression,
        array $eventBindings,
        int $typeRank,
        int $candidateLimit,
        ?array $cursorData,
    ): Builder {
        if ($cursorData !== null && $cursorData['timestamp'] <= self::MAX_DATABASE_TIMESTAMP) {
            $cursorAt = Carbon::createFromTimestamp($cursorData['timestamp'], 'UTC')
                ->toDateTimeString();
            $idColumn = $query->getModel()->qualifyColumn('id');

            $query->where(function (Builder $older) use (
                $cursorAt,
                $cursorData,
                $eventBindings,
                $eventExpression,
                $idColumn,
                $typeRank,
            ): void {
                $older->whereRaw(
                    $eventExpression.' < ?',
                    [...$eventBindings, $cursorAt],
                );

                if ($typeRank > $cursorData['type_rank']) {
                    return;
                }

                $older->orWhere(function (Builder $sameSecond) use (
                    $cursorAt,
                    $cursorData,
                    $eventBindings,
                    $eventExpression,
                    $idColumn,
                    $typeRank,
                ): void {
                    $sameSecond->whereRaw(
                        $eventExpression.' = ?',
                        [...$eventBindings, $cursorAt],
                    );

                    if ($typeRank === $cursorData['type_rank']) {
                        $sameSecond->where($idColumn, '<', $cursorData['id']);
                    }
                });
            });
        }

        // All source timestamps use the schema's second precision; id is the exact tie-breaker in sortKey().
        return $query
            ->orderByRaw($eventExpression.' DESC', $eventBindings)
            ->orderByDesc($query->getModel()->qualifyColumn('id'))
            ->limit($candidateLimit);
    }

    private function total(Pair $pair): int
    {
        $pairId = (int) $pair->id;

        return Expense::query()
            ->where('scope_type', ScopeTypeEnum::PAIR->value)
            ->where('scope_id', $pairId)
            ->count()
            + Debt::query()
                ->where('scope_type', ScopeTypeEnum::PAIR->value)
                ->where('scope_id', $pairId)
                ->count()
            + BorrowRequest::query()
                ->where('pair_id', $pairId)
                ->count()
            + ObligationConsolidationProposal::query()
                ->where('pair_id', $pairId)
                ->count()
            + CashPaymentRequest::query()
                ->where('scope_type', ScopeTypeEnum::PAIR->value)
                ->where('scope_id', $pairId)
                ->count();
    }

    private function eventAt(
        ?Carbon $updatedAt,
        ?Carbon $createdAt,
        ?Carbon $fallbackAt = null,
        ?Carbon $defaultAt = null,
    ): string
    {
        return ($updatedAt ?? $createdAt ?? $fallbackAt ?? $defaultAt ?? now())->toIso8601String();
    }

    /**
     * @param  array<string,mixed>  $item
     */
    private function sortKey(array $item): string
    {
        $eventTimestamp = Carbon::parse((string) $item['event_at'])->getTimestamp();

        return sprintf(
            '%020d|%02d|%010d',
            $eventTimestamp,
            (int) $item['_type_rank'],
            (int) $item['id'],
        );
    }

    private function encodeCursor(string $sortKey): string
    {
        return rtrim(strtr(base64_encode($sortKey), '+/', '-_'), '=');
    }

    /**
     * @return array{sort_key:string,timestamp:int,type_rank:int,id:int}|null
     */
    private function decodeCursor(?string $cursor): ?array
    {
        $cursor = is_string($cursor) ? trim($cursor) : '';
        if ($cursor === '') {
            return null;
        }

        $decoded = base64_decode(strtr($cursor, '-_', '+/'), true);
        if (! is_string($decoded) || ! preg_match('/^\d{20}\|\d{2}\|\d{10}$/', $decoded)) {
            return null;
        }

        [$timestamp, $typeRank, $id] = explode('|', $decoded);

        return [
            'sort_key' => $decoded,
            'timestamp' => (int) $timestamp,
            'type_rank' => (int) $typeRank,
            'id' => (int) $id,
        ];
    }
}
