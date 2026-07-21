<?php

declare(strict_types=1);

namespace App\Http\Controllers\Admin\Api;

use App\Domain\Obligations\Enums\ObligationStatusEnum;
use App\Domain\Payments\Enums\CashPaymentRequestStatusEnum;
use App\Domain\Users\Models\User;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

final class ShowUserController extends Controller
{
    public function __invoke(Request $request, User $user): JsonResponse
    {
        $canViewSensitive = $request->user()->can('admin.users.view_sensitive');

        activity('admin')
            ->causedBy($request->user())
            ->performedOn($user)
            ->event('user_viewed')
            ->withProperties([
                'viewer_id' => $request->user()->id,
                'ip' => $request->ip(),
            ])
            ->log('admin.user.viewed');

        return response()->json([
            'data' => [
                'id' => $user->id,
                'profile' => [
                    'full_name' => $user->full_name,
                    'first_name' => $user->first_name,
                    'last_name' => $user->last_name,
                    'middle_name' => $user->middle_name,
                    'phone' => $user->phone,
                    'pinfl' => $canViewSensitive ? $user->pinfl : $this->mask($user->pinfl),
                    'date_of_birth' => $canViewSensitive ? $user->date_of_birth?->toDateString() : null,
                    'gender' => $canViewSensitive ? $user->gender : null,
                ],
                'status' => [
                    'value' => $user->status->value,
                    'label' => $user->status->label(),
                ],
                'identification' => [
                    'status' => [
                        'value' => $user->identification_status->value,
                        'label' => $user->identification_status->label(),
                    ],
                    'provider' => $user->identification_provider,
                    'identified_at' => $user->identified_at?->toIso8601String(),
                ],
                'roles' => $user->getRoleNames()->values(),
                'balance_totals' => $user->balanceTotals()
                    ->orderBy('currency_code')
                    ->get()
                    ->map(fn ($total): array => [
                        'currency_code' => $total->currency_code->value,
                        'balance_type' => [
                            'value' => $total->balance_type->value,
                            'label' => $total->balance_type->label(),
                        ],
                        'amount_minor' => $total->amount_minor,
                    ])
                    ->values(),
                'financial_summary' => $this->financialSummary($user),
                'devices' => $user->devices()
                    ->latest('id')
                    ->limit(10)
                    ->get()
                    ->map(fn ($device): array => [
                        'id' => $device->id,
                        'platform' => $device->platform,
                        'app_env' => $device->app_env,
                        'is_active' => $device->is_active,
                        'last_seen_at' => $device->last_seen_at?->toIso8601String(),
                        'created_at' => $device->created_at?->toIso8601String(),
                    ])
                    ->values(),
                'identity_verifications' => $user->identityVerifications()
                    ->latest('id')
                    ->limit(10)
                    ->get()
                    ->map(fn ($verification): array => [
                        'id' => $verification->id,
                        'provider' => $verification->provider,
                        'external_id' => $verification->external_id,
                        'status' => [
                            'value' => $verification->status->value,
                            'label' => $verification->status->label(),
                        ],
                        'created_at' => $verification->created_at?->toIso8601String(),
                        'completed_at' => $verification->completed_at?->toIso8601String(),
                    ])
                    ->values(),
                'legal_acceptances' => $user->legalAcceptances()
                    ->with('legalDocumentVersion.document')
                    ->latest('id')
                    ->limit(20)
                    ->get()
                    ->map(fn ($acceptance): array => [
                        'id' => $acceptance->id,
                        'document_code' => $acceptance->legalDocumentVersion?->document?->code,
                        'version' => $acceptance->legalDocumentVersion?->version,
                        'content_hash' => $acceptance->content_hash,
                        'accepted_at' => $acceptance->accepted_at?->toIso8601String(),
                    ])
                    ->values(),
                'created_at' => $user->created_at?->toIso8601String(),
                'updated_at' => $user->updated_at?->toIso8601String(),
                'deleted_at' => $user->deleted_at?->toIso8601String(),
            ],
        ]);
    }

    /**
     * @return array<string, mixed>
     */
    private function financialSummary(User $user): array
    {
        $openObligations = DB::table('obligations')
            ->where('status', ObligationStatusEnum::OPEN->value)
            ->where(function ($query) use ($user): void {
                $query->where('debtor_id', $user->id)
                    ->orWhere('creditor_id', $user->id);
            })
            ->selectRaw('currency_code, debtor_id, creditor_id, sum(amount) as amount, count(*) as count')
            ->groupBy('currency_code', 'debtor_id', 'creditor_id')
            ->get();

        return [
            'open_obligations_count' => (int) $openObligations->sum('count'),
            'owes_by_currency' => $openObligations
                ->where('debtor_id', $user->id)
                ->groupBy('currency_code')
                ->map(fn ($rows): int => (int) $rows->sum('amount'))
                ->all(),
            'owed_by_currency' => $openObligations
                ->where('creditor_id', $user->id)
                ->groupBy('currency_code')
                ->map(fn ($rows): int => (int) $rows->sum('amount'))
                ->all(),
            'pending_cash_as_payer' => DB::table('cash_payment_requests')
                ->where('payer_id', $user->id)
                ->where('status', CashPaymentRequestStatusEnum::PENDING->value)
                ->count(),
            'pending_cash_as_receiver' => DB::table('cash_payment_requests')
                ->where('receiver_id', $user->id)
                ->where('status', CashPaymentRequestStatusEnum::PENDING->value)
                ->count(),
            'disputed_cash_requests' => DB::table('cash_payment_requests')
                ->where(function ($query) use ($user): void {
                    $query->where('payer_id', $user->id)
                        ->orWhere('receiver_id', $user->id);
                })
                ->where('status', CashPaymentRequestStatusEnum::DISPUTED->value)
                ->count(),
        ];
    }

    private function mask(?string $value): ?string
    {
        if ($value === null || $value === '') {
            return $value;
        }

        return str_repeat('*', max(strlen($value) - 4, 0)).substr($value, -4);
    }
}
