<?php

declare(strict_types=1);

namespace App\Domain\Users\Actions;

use App\Domain\Shared\Enums\CurrencyCodeEnum;
use App\Domain\Shared\Support\CurrencyConverter;
use App\Domain\Users\Enums\UserBalanceTypeEnum;
use Illuminate\Support\Facades\DB;

final readonly class GetUserBalanceTotalsAction
{
    public function __construct(
        private CurrencyConverter $converter,
    ) {
    }

    /**
     * @return array{
     *   currency_code:string,
     *   pay_minor:int,
     *   receive_minor:int,
     *   pay_by_currency_minor:array<string,int>,
     *   receive_by_currency_minor:array<string,int>,
     *   overall_by_view_currency_minor:array<string,array{pay_minor:int,receive_minor:int}>
     * }
     */
    public function execute(int $userId): array
    {
        $defaultCurrency = CurrencyCodeEnum::tryFrom(
            strtoupper((string) config('currency.default_code', CurrencyCodeEnum::UZS->value))
        ) ?? CurrencyCodeEnum::UZS;

        $rows = DB::table('user_balance_totals')
            ->where('user_id', $userId)
            ->get(['balance_type', 'currency_code', 'amount_minor']);

        $payByCurrencyMinor = [];
        $receiveByCurrencyMinor = [];

        foreach ($rows as $row) {
            $amountMinor = (int) $row->amount_minor;
            if ($amountMinor <= 0) {
                continue;
            }

            $currencyCode = strtoupper((string) $row->currency_code);
            if (! preg_match('/^[A-Z]{3}$/', $currencyCode)) {
                continue;
            }

            $balanceType = strtolower((string) $row->balance_type);
            if ($balanceType === UserBalanceTypeEnum::PAY->value) {
                $payByCurrencyMinor[$currencyCode] = (int) ($payByCurrencyMinor[$currencyCode] ?? 0) + $amountMinor;

                continue;
            }

            if ($balanceType === UserBalanceTypeEnum::RECEIVE->value) {
                $receiveByCurrencyMinor[$currencyCode] = (int) ($receiveByCurrencyMinor[$currencyCode] ?? 0) + $amountMinor;
            }
        }

        ksort($payByCurrencyMinor);
        ksort($receiveByCurrencyMinor);

        $payMinor = $this->sumConvertedByCurrency($payByCurrencyMinor, $defaultCurrency);
        $receiveMinor = $this->sumConvertedByCurrency($receiveByCurrencyMinor, $defaultCurrency);

        $viewCurrencies = [
            CurrencyCodeEnum::UZS,
            CurrencyCodeEnum::USD,
        ];
        if (! in_array($defaultCurrency, $viewCurrencies, true)) {
            $viewCurrencies[] = $defaultCurrency;
        }

        $overallByViewCurrencyMinor = [];
        foreach ($viewCurrencies as $viewCurrency) {
            $overallByViewCurrencyMinor[$viewCurrency->value] = [
                'pay_minor' => $this->sumConvertedByCurrency($payByCurrencyMinor, $viewCurrency),
                'receive_minor' => $this->sumConvertedByCurrency($receiveByCurrencyMinor, $viewCurrency),
            ];
        }

        return [
            'currency_code' => $defaultCurrency->value,
            'pay_minor' => $payMinor,
            'receive_minor' => $receiveMinor,
            'pay_by_currency_minor' => $payByCurrencyMinor,
            'receive_by_currency_minor' => $receiveByCurrencyMinor,
            'overall_by_view_currency_minor' => $overallByViewCurrencyMinor,
        ];
    }

    /**
     * @param array<string,int> $amountsByCurrencyMinor
     */
    private function sumConvertedByCurrency(array $amountsByCurrencyMinor, CurrencyCodeEnum $targetCurrency): int
    {
        $total = 0;

        foreach ($amountsByCurrencyMinor as $currencyCode => $minor) {
            $amountMinor = (int) $minor;
            if ($amountMinor <= 0) {
                continue;
            }

            $sourceCurrency = CurrencyCodeEnum::tryFrom((string) $currencyCode);
            if (! $sourceCurrency instanceof CurrencyCodeEnum) {
                continue;
            }

            $total += $this->converter->convertMinor($amountMinor, $sourceCurrency, $targetCurrency);
        }

        return $total;
    }
}
