<?php

declare(strict_types=1);

namespace App\Domain\Obligations\Actions;

use App\Domain\Debts\Enums\DebtModeEnum;
use App\Domain\Debts\Models\Debt;
use App\Domain\Debts\Models\DebtParticipant;
use App\Domain\Expenses\Models\Expense;
use App\Domain\Expenses\Models\ExpenseParticipant;
use App\Domain\Obligations\Enums\ObligationSourceTypeEnum;
use App\Domain\Obligations\Support\OverdueBucket;
use App\Domain\Shared\Support\Money;
use App\Domain\Users\Models\User;
use Illuminate\Support\Arr;

final class BuildObligationAcceptanceDocumentAction
{
    private const VERSION = '2026-05-02';

    /**
     * @return array<string,mixed>
     */
    public function forExpense(Expense $expense, int $participantUserId): array
    {
        $expense->loadMissing(['creator', 'paidBy', 'participants.user']);

        /** @var ExpenseParticipant|null $participant */
        $participant = $expense->participants
            ->first(static fn (ExpenseParticipant $row): bool => (int) $row->user_id === $participantUserId);

        if (! $participant instanceof ExpenseParticipant) {
            return [];
        }

        $creditorId = (int) ($expense->paid_by_user_id ?: $expense->creator_id);
        $participantUser = $participant->user;
        $creditor = $creditorId === (int) $expense->creator_id ? $expense->creator : $expense->paidBy;
        $amountMinor = (int) ($participant->share_amount ?? 0);

        $payload = $this->basePayload(
            sourceType: ObligationSourceTypeEnum::EXPENSE,
            scopeType: (int) $expense->scope_type->value,
            scopeId: (int) $expense->scope_id,
            sourceId: (int) $expense->id,
            participantUserId: $participantUserId,
            creditorId: $creditorId,
            debtorId: $participantUserId,
            creditor: $creditor,
            debtor: $participantUser,
            amountMinor: $amountMinor,
            currencyCode: (string) $expense->currency_code->value,
            title: (string) $expense->title,
            note: $expense->note,
            period: $expense->period,
            dueDate: $expense->due_date?->toDateString(),
            legalizationRequested: (bool) $expense->legalization_requested,
            additional: [
                'expense' => [
                    'creator_id' => (int) $expense->creator_id,
                    'paid_by_user_id' => $expense->paid_by_user_id === null ? null : (int) $expense->paid_by_user_id,
                    'planned_amount' => Money::fromMinor((int) $expense->planned_amount),
                    'split_type' => (int) $expense->split_type->value,
                ],
            ],
        );

        return $this->withHash($payload);
    }

    /**
     * @return array<string,mixed>
     */
    public function forDebt(Debt $debt, int $participantUserId): array
    {
        $debt->loadMissing(['creator', 'borrower', 'participants.user']);

        /** @var DebtParticipant|null $participant */
        $participant = $debt->participants
            ->first(static fn (DebtParticipant $row): bool => (int) $row->user_id === $participantUserId);

        if (! $participant instanceof DebtParticipant) {
            return [];
        }

        $creditorId = $debt->mode === DebtModeEnum::COLLECT_ONLY
            ? (int) $debt->creator_id
            : (int) $debt->borrower_id;
        $creditor = $creditorId === (int) $debt->creator_id ? $debt->creator : $debt->borrower;
        $amountMinor = Money::toMinor((string) $participant->planned_amount);

        $payload = $this->basePayload(
            sourceType: ObligationSourceTypeEnum::DEBT,
            scopeType: (int) $debt->scope_type->value,
            scopeId: (int) $debt->scope_id,
            sourceId: (int) $debt->id,
            participantUserId: $participantUserId,
            creditorId: $creditorId,
            debtorId: $participantUserId,
            creditor: $creditor,
            debtor: $participant->user,
            amountMinor: $amountMinor,
            currencyCode: (string) $debt->currency_code->value,
            title: (string) $debt->title,
            note: $debt->note,
            period: $debt->period,
            dueDate: $debt->due_date?->toDateString(),
            legalizationRequested: (bool) $debt->legalization_requested,
            additional: [
                'debt' => [
                    'creator_id' => (int) $debt->creator_id,
                    'borrower_id' => (int) $debt->borrower_id,
                    'mode' => (int) $debt->mode->value,
                    'split_type' => (int) $debt->split_type->value,
                ],
            ],
        );

        return $this->withHash($payload);
    }

    /**
     * @return array<string,mixed>
     */
    private function basePayload(
        ObligationSourceTypeEnum $sourceType,
        int $scopeType,
        int $scopeId,
        int $sourceId,
        int $participantUserId,
        int $creditorId,
        int $debtorId,
        ?User $creditor,
        ?User $debtor,
        int $amountMinor,
        string $currencyCode,
        string $title,
        ?string $note,
        ?string $period,
        ?string $dueDate,
        bool $legalizationRequested,
        array $additional = [],
    ): array {
        $acceptanceText = 'I confirm that I reviewed this obligation document, the amount, due date, parties, and details. I accept responsibility to repay this obligation according to these terms.';
        $legalNote = $legalizationRequested
            ? 'This obligation was created with legal evidence mode enabled. If it remains unpaid, Qarz-Qurs may provide an evidence package to the creditor on request. Qarz-Qurs does not submit claims to court automatically.'
            : 'This is a normal in-app obligation acceptance record. It is not marked for legal evidence package export.';

        return [
            'document_type' => 'obligation_acceptance',
            'version' => self::VERSION,
            'title' => $sourceType->label().' obligation acceptance',
            'source_type' => $sourceType->value,
            'source_type_label' => $sourceType->label(),
            'source_id' => $sourceId,
            'scope_type' => $scopeType,
            'scope_id' => $scopeId,
            'participant_user_id' => $participantUserId,
            'creditor_id' => $creditorId,
            'debtor_id' => $debtorId,
            'amount' => Money::fromMinor($amountMinor),
            'amount_minor' => $amountMinor,
            'currency_code' => strtoupper($currencyCode),
            'due_date' => $dueDate,
            'legalization_requested' => $legalizationRequested,
            'legal_evidence_eligible' => $legalizationRequested,
            'overdue' => OverdueBucket::fromDueDate($dueDate),
            'summary' => [
                'title' => $title,
                'note' => $note,
                'period' => $period,
                'creditor_name' => $this->userName($creditor, $creditorId),
                'debtor_name' => $this->userName($debtor, $debtorId),
            ],
            'acceptance_text' => $acceptanceText,
            'checkbox_label' => 'I reviewed the document and accept this obligation.',
            'legal_note' => $legalNote,
            ...$additional,
        ];
    }

    /**
     * @param  array<string,mixed>  $payload
     * @return array<string,mixed>
     */
    private function withHash(array $payload): array
    {
        $canonical = $this->canonicalize($payload);
        $hash = hash('sha256', json_encode($canonical, JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE));

        return [
            ...$payload,
            'content_hash' => $hash,
        ];
    }

    private function userName(?User $user, int $fallbackId): string
    {
        $name = trim((string) ($user?->full_name ?? ''));

        return $name === '' ? 'User #'.$fallbackId : $name;
    }

    private function canonicalize(mixed $value): mixed
    {
        if (! is_array($value)) {
            return $value;
        }

        $result = [];
        foreach ($value as $key => $item) {
            if ($key === 'content_hash') {
                continue;
            }

            $result[$key] = $this->canonicalize($item);
        }

        if (! Arr::isList($result)) {
            ksort($result);
        }

        return $result;
    }
}
