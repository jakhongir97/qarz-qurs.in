<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\User;

use App\Domain\Identity\Enums\UserIdentificationStatusEnum;
use App\Domain\Legal\Actions\GetUserLegalStatusAction;
use App\Domain\Shared\Support\Money;
use App\Domain\Shared\Enums\CurrencyCodeEnum;
use App\Domain\Users\Actions\GetUserBalanceTotalsAction;
use App\Domain\Users\Actions\SyncUserBalanceTotalsAction;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class MeController extends Controller
{
    public function __construct(
        private readonly SyncUserBalanceTotalsAction $syncUserBalanceTotals,
        private readonly GetUserBalanceTotalsAction $getUserBalanceTotals,
        private readonly GetUserLegalStatusAction $getUserLegalStatus,
    ) {
    }

    public function __invoke(Request $request): JsonResponse
    {
        $user = $request->user()->fresh();
        $userId = (int) $user->getKey();
        $this->syncUserBalanceTotals->execute([$userId]);
        $totals = $this->getUserBalanceTotals->execute($userId);
        $selectedCurrencyCode = strtoupper((string) $totals['currency_code']);
        $payByCurrencyMinor = (array) $totals['pay_by_currency_minor'];
        $receiveByCurrencyMinor = (array) $totals['receive_by_currency_minor'];
        $overallByViewCurrencyMinor = (array) $totals['overall_by_view_currency_minor'];

        $balancesByCurrency = $this->formatBalancesByCurrency($payByCurrencyMinor, $receiveByCurrencyMinor);
        $totalsByViewCurrency = $this->formatTotalsByViewCurrency($overallByViewCurrencyMinor);

        return response()->json([
            'id' => $user->id,
            'phone' => $user->phone,
            'first_name' => $user->first_name,
            'last_name' => $user->last_name,
            'middle_name' => $user->middle_name,
            'role' => $user->role,
            'status' => $user->status->value,
            'identification' => [
                'status' => $user->identification_status->value,
                'provider' => $user->identification_provider,
                'pinfl' => $user->pinfl,
                'date_of_birth' => $user->date_of_birth?->format('Y-m-d'),
                'gender' => $user->gender,
                'identified_at' => $user->identified_at?->toIso8601String(),
                'requires_identification' => $user->identification_status !== UserIdentificationStatusEnum::VERIFIED,
            ],
            'legal' => $this->getUserLegalStatus->execute($user, 'app'),
            'balance' => [
                'selected_currency_code' => $selectedCurrencyCode,
                'totals_by_view_currency' => $totalsByViewCurrency,
                'balances_by_currency' => $balancesByCurrency,
            ],
        ]);
    }

    /**
     * @param array<string,int> $payByCurrencyMinor
     * @param array<string,int> $receiveByCurrencyMinor
     * @return array<int,array{currency_code:string,pay:string,receive:string,balance:string}>
     */
    private function formatBalancesByCurrency(array $payByCurrencyMinor, array $receiveByCurrencyMinor): array
    {
        $currencyCodes = $this->sortedCurrencyCodes(array_merge(
            [CurrencyCodeEnum::UZS->value, CurrencyCodeEnum::USD->value],
            array_keys($payByCurrencyMinor),
            array_keys($receiveByCurrencyMinor),
        ));

        $balances = [];
        foreach ($currencyCodes as $currencyCode) {
            $payMinor = (int) ($payByCurrencyMinor[$currencyCode] ?? 0);
            $receiveMinor = (int) ($receiveByCurrencyMinor[$currencyCode] ?? 0);
            $balances[] = [
                'currency_code' => $currencyCode,
                'pay' => Money::fromMinor($payMinor),
                'receive' => Money::fromMinor($receiveMinor),
                'balance' => Money::fromMinor($receiveMinor - $payMinor),
            ];
        }

        return $balances;
    }

    /**
     * @param array<string,array{pay_minor:int,receive_minor:int}> $overallByViewCurrencyMinor
     * @return array<string,array{pay:string,receive:string,balance:string}>
     */
    private function formatTotalsByViewCurrency(array $overallByViewCurrencyMinor): array
    {
        $currencyCodes = $this->sortedCurrencyCodes(array_merge(
            [CurrencyCodeEnum::UZS->value, CurrencyCodeEnum::USD->value],
            array_keys($overallByViewCurrencyMinor),
        ));

        $rows = [];
        foreach ($currencyCodes as $currencyCode) {
            $payMinor = (int) (($overallByViewCurrencyMinor[$currencyCode]['pay_minor'] ?? 0));
            $receiveMinor = (int) (($overallByViewCurrencyMinor[$currencyCode]['receive_minor'] ?? 0));

            $rows[$currencyCode] = [
                'pay' => Money::fromMinor($payMinor),
                'receive' => Money::fromMinor($receiveMinor),
                'balance' => Money::fromMinor($receiveMinor - $payMinor),
            ];
        }

        return $rows;
    }

    /**
     * @param array<int|string,mixed> $currencyCodes
     * @return array<int,string>
     */
    private function sortedCurrencyCodes(array $currencyCodes): array
    {
        $unique = [];
        foreach ($currencyCodes as $code) {
            $currencyCode = strtoupper(trim((string) $code));
            if (! preg_match('/^[A-Z]{3}$/', $currencyCode)) {
                continue;
            }

            $unique[$currencyCode] = true;
        }

        $codes = array_keys($unique);
        usort($codes, static function (string $a, string $b): int {
            $priority = static fn (string $code): int => match ($code) {
                CurrencyCodeEnum::UZS->value => 0,
                CurrencyCodeEnum::USD->value => 1,
                default => 2,
            };

            $pa = $priority($a);
            $pb = $priority($b);

            if ($pa !== $pb) {
                return $pa <=> $pb;
            }

            return $a <=> $b;
        });

        return array_values($codes);
    }
}
