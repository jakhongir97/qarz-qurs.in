<?php

declare(strict_types=1);

namespace App\Domain\Obligations\Support;

use Illuminate\Support\Carbon;

final class OverdueBucket
{
    /**
     * @return array{
     *     due_date:string|null,
     *     days_overdue:int|null,
     *     bucket:string,
     *     label:string,
     *     formal_notice_available:bool,
     *     evidence_package_recommended:bool
     * }
     */
    public static function fromDueDate(mixed $dueDate, bool $settled = false): array
    {
        if ($settled) {
            return self::payload($dueDate, null, 'settled', 'Settled', false, false);
        }

        if ($dueDate === null || $dueDate === '') {
            return self::payload(null, null, 'unpaid_no_due_date', 'Unpaid, no due date', false, false);
        }

        $date = $dueDate instanceof Carbon
            ? $dueDate->copy()->startOfDay()
            : Carbon::parse((string) $dueDate)->startOfDay();

        $today = now()->startOfDay();
        if ($date->greaterThanOrEqualTo($today)) {
            return self::payload($date, 0, 'current', 'Current', false, false);
        }

        $days = (int) $date->diffInDays($today);

        if ($days <= 30) {
            return self::payload($date, $days, '1_30', '1-30 days overdue', false, false);
        }

        if ($days <= 60) {
            return self::payload($date, $days, '31_60', '31-60 days overdue', true, false);
        }

        if ($days <= 90) {
            return self::payload($date, $days, '61_90', '61-90 days overdue', true, false);
        }

        return self::payload($date, $days, '90_plus', '90+ days overdue', true, true);
    }

    /**
     * @return array<string,mixed>
     */
    private static function payload(
        mixed $dueDate,
        ?int $daysOverdue,
        string $bucket,
        string $label,
        bool $formalNoticeAvailable,
        bool $evidencePackageRecommended,
    ): array {
        return [
            'due_date' => $dueDate instanceof Carbon ? $dueDate->toDateString() : $dueDate,
            'days_overdue' => $daysOverdue,
            'bucket' => $bucket,
            'label' => $label,
            'formal_notice_available' => $formalNoticeAvailable,
            'evidence_package_recommended' => $evidencePackageRecommended,
        ];
    }
}
