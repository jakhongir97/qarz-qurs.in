<?php

declare(strict_types=1);

namespace App\Domain\Payments\Actions\Core;

use App\Domain\Payments\Enums\PayModeEnum;
use App\Domain\Shared\Enums\CurrencyCodeEnum;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;
use App\Domain\Shared\Support\CurrencyConverter;

final readonly class PreparePayAmountAction
{
    public function __construct(
        private PreviewPayCoreAction $previewCore,
        private CurrencyConverter $converter,
    ) {
    }

    /**
     * @return array{
     *   source_currency: CurrencyCodeEnum|null,
     *   pay_currency: CurrencyCodeEnum,
     *   source_currency_code_filter: string|null,
     *   source_amount_minor: int,
     *   pay_amount_minor: int,
     *   fx_rate: string|null
     * }
     */
    public function execute(
        ScopeTypeEnum $scopeType,
        int $scopeId,
        int $payerId,
        PayModeEnum $mode,
        ?array $target,
        ?int $requestedPayAmountMinor,
        ?string $requestedPayCurrencyCode = null,
        ?string $requestedSourceCurrencyCode = null,
    ): array {
        $sourceCurrencyFilter = $this->resolveOptionalSourceCurrencyFilter($requestedSourceCurrencyCode);

        $sourceCurrency = $this->previewCore->resolveSourceCurrency(
            scopeType: $scopeType,
            scopeId: $scopeId,
            payerId: $payerId,
            mode: $mode,
            target: $target,
            sourceCurrencyCode: $sourceCurrencyFilter?->value,
        );

        $payCurrency = $this->resolvePayCurrency(
            requestedCode: $requestedPayCurrencyCode,
            fallbackCode: (string) config('currency.default_code', CurrencyCodeEnum::UZS->value),
        );

        if ($requestedPayAmountMinor !== null && $requestedPayAmountMinor <= 0) {
            throw new DomainException(
                message: 'Payment amount must be greater than zero.',
                status: 422,
                codeKey: 'payment.amount_invalid'
            );
        }

        if ($sourceCurrency === null) {
            $payAmount = $requestedPayAmountMinor ?? 0;

            return [
                'source_currency' => null,
                'pay_currency' => $payCurrency,
                'source_currency_code_filter' => $sourceCurrencyFilter?->value,
                'source_amount_minor' => $payAmount,
                'pay_amount_minor' => $payAmount,
                'fx_rate' => null,
            ];
        }

        if ($requestedPayAmountMinor !== null) {
            $payAmountMinor = $requestedPayAmountMinor;
            $sourceAmountMinor = $this->converter->convertMinor($payAmountMinor, $payCurrency, $sourceCurrency);

            if ($payAmountMinor > 0 && $sourceAmountMinor <= 0) {
                throw new DomainException(
                    message: 'Payment amount is too small after currency conversion.',
                    status: 422,
                    codeKey: 'payment.amount_too_small_after_conversion'
                );
            }
        } else {
            $sourceAmountMinor = $this->previewCore->totalDue(
                scopeType: $scopeType,
                scopeId: $scopeId,
                payerId: $payerId,
                mode: $mode,
                target: $target,
                sourceCurrencyCode: $sourceCurrencyFilter?->value,
            );
            $payAmountMinor = $this->converter->convertMinor($sourceAmountMinor, $sourceCurrency, $payCurrency);
        }

        return [
            'source_currency' => $sourceCurrency,
            'pay_currency' => $payCurrency,
            'source_currency_code_filter' => $sourceCurrencyFilter?->value,
            'source_amount_minor' => $sourceAmountMinor,
            'pay_amount_minor' => $payAmountMinor,
            'fx_rate' => $sourceCurrency === $payCurrency
                ? null
                : $this->converter->rateFromTo($sourceCurrency, $payCurrency),
        ];
    }

    private function resolvePayCurrency(?string $requestedCode, string $fallbackCode): CurrencyCodeEnum
    {
        $code = strtoupper((string) ($requestedCode !== null && $requestedCode !== '' ? $requestedCode : $fallbackCode));

        try {
            return CurrencyCodeEnum::from($code);
        } catch (\ValueError) {
            throw new DomainException(
                message: 'Unsupported pay currency.',
                status: 422,
                codeKey: 'payment.currency_not_supported'
            );
        }
    }

    private function resolveOptionalSourceCurrencyFilter(?string $requestedCode): ?CurrencyCodeEnum
    {
        if (! is_string($requestedCode) || trim($requestedCode) === '') {
            return null;
        }

        try {
            return CurrencyCodeEnum::from(strtoupper(trim($requestedCode)));
        } catch (\ValueError) {
            throw new DomainException(
                message: 'Unsupported source currency filter.',
                status: 422,
                codeKey: 'payment.currency_not_supported'
            );
        }
    }
}
