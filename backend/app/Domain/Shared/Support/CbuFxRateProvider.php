<?php

declare(strict_types=1);

namespace App\Domain\Shared\Support;

use App\Domain\Shared\Exceptions\DomainException;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use Throwable;

final class CbuFxRateProvider
{
    /** @var array<string, string>|null */
    private ?array $requestRatesToUzs = null;

    public function rateFromTo(string $fromCurrencyCode, string $toCurrencyCode): string
    {
        $from = strtoupper(trim($fromCurrencyCode));
        $to = strtoupper(trim($toCurrencyCode));

        if ($from === $to) {
            return '1.000000';
        }

        $fromRate = $this->rateToUzs($from);
        $toRate = $this->rateToUzs($to);

        $crossRate = (float) $fromRate / (float) $toRate;
        if ($crossRate <= 0.0) {
            throw new DomainException(
                message: 'FX rate is invalid.',
                status: 500,
                codeKey: 'currency.rate_invalid'
            );
        }

        return number_format($crossRate, 12, '.', '');
    }

    public function rateToUzs(string $currencyCode): string
    {
        if ($currencyCode === 'UZS') {
            return '1.000000';
        }

        $rates = $this->ratesToUzs();
        if (array_key_exists($currencyCode, $rates)) {
            return $rates[$currencyCode];
        }

        throw new DomainException(
            message: 'FX rate is not available for the selected currency.',
            status: 503,
            codeKey: 'currency.rate_not_available'
        );
    }

    /**
     * @return array<string, string>
     */
    private function ratesToUzs(): array
    {
        if ($this->requestRatesToUzs !== null) {
            return $this->requestRatesToUzs;
        }

        $fallback = $this->fallbackRatesToUzs();
        $provider = (string) config('currency.fx.provider', 'cbu');
        if ($provider !== 'cbu') {
            $this->requestRatesToUzs = $fallback;

            return $this->requestRatesToUzs;
        }

        $cached = $this->readCachedRatesToUzs();
        if ($cached !== null) {
            $this->requestRatesToUzs = array_replace($fallback, $cached);
            $this->requestRatesToUzs['UZS'] = '1.000000';

            return $this->requestRatesToUzs;
        }

        $live = $this->fetchLiveRatesToUzs();
        if ($live !== null) {
            $resolved = array_replace($fallback, $live);
            $resolved['UZS'] = '1.000000';

            $this->writeCachedRatesToUzs($resolved);
            $this->requestRatesToUzs = $resolved;

            return $this->requestRatesToUzs;
        }

        $this->requestRatesToUzs = $fallback;

        return $this->requestRatesToUzs;
    }

    /**
     * @return array<string, string>|null
     */
    private function fetchLiveRatesToUzs(): ?array
    {
        $url = trim((string) config('currency.fx.cbu.json_url', ''));
        if ($url === '') {
            return null;
        }

        $timeoutSeconds = max(1, (int) config('currency.fx.timeout_seconds', 4));

        try {
            $response = Http::acceptJson()
                ->timeout($timeoutSeconds)
                ->get($url);
        } catch (Throwable $e) {
            Log::warning('CBU FX fetch failed.', ['error' => $e->getMessage()]);

            return null;
        }

        if (! $response->ok()) {
            Log::warning('CBU FX fetch returned non-OK status.', ['status' => $response->status()]);

            return null;
        }

        $payload = $response->json();
        if (! is_array($payload)) {
            return null;
        }

        $rates = [];
        foreach ($payload as $row) {
            if (! is_array($row)) {
                continue;
            }

            $code = strtoupper((string) ($row['Ccy'] ?? $row['ccy'] ?? ''));
            if (! preg_match('/^[A-Z]{3}$/', $code)) {
                continue;
            }

            $rate = $this->normalizeDecimal($row['Rate'] ?? $row['rate'] ?? null);
            $nominal = $this->normalizeDecimal($row['Nominal'] ?? $row['nominal'] ?? '1');
            if ($rate === null || $nominal === null) {
                continue;
            }

            $perUnit = (float) $rate / (float) $nominal;
            if ($perUnit <= 0.0) {
                continue;
            }

            $rates[$code] = number_format($perUnit, 6, '.', '');
        }

        if ($rates === []) {
            return null;
        }

        return $rates;
    }

    /**
     * @return array<string, string>
     */
    private function fallbackRatesToUzs(): array
    {
        $fallback = ['UZS' => '1.000000'];

        $usdFallback = $this->normalizeDecimal((string) config('currency.rates.usd_to_uzs', '12700'));
        if ($usdFallback !== null) {
            $fallback['USD'] = $usdFallback;
        }

        /** @var mixed $configured */
        $configured = config('currency.rates.fallback_to_uzs', []);
        if (is_array($configured)) {
            foreach ($configured as $code => $value) {
                $normalizedCode = strtoupper(trim((string) $code));
                if (! preg_match('/^[A-Z]{3}$/', $normalizedCode) || $normalizedCode === 'UZS') {
                    continue;
                }

                $normalizedValue = $this->normalizeDecimal($value);
                if ($normalizedValue !== null) {
                    $fallback[$normalizedCode] = $normalizedValue;
                }
            }
        }

        return $fallback;
    }

    /**
     * @return array<string, string>|null
     */
    private function readCachedRatesToUzs(): ?array
    {
        $cacheKey = (string) config('currency.fx.cache_key_rates_to_uzs', 'currency.fx.rates_to_uzs');

        try {
            /** @var mixed $value */
            $value = Cache::get($cacheKey);
        } catch (Throwable $e) {
            Log::warning('CBU FX cache read failed.', ['error' => $e->getMessage()]);

            return null;
        }

        if (! is_array($value)) {
            return null;
        }

        $normalized = [];
        foreach ($value as $code => $rate) {
            $normalizedCode = strtoupper(trim((string) $code));
            if (! preg_match('/^[A-Z]{3}$/', $normalizedCode)) {
                continue;
            }

            $normalizedRate = $this->normalizeDecimal($rate);
            if ($normalizedRate === null) {
                continue;
            }

            $normalized[$normalizedCode] = $normalizedRate;
        }

        return $normalized === [] ? null : $normalized;
    }

    /**
     * @param array<string, string> $rates
     */
    private function writeCachedRatesToUzs(array $rates): void
    {
        $cacheKey = (string) config('currency.fx.cache_key_rates_to_uzs', 'currency.fx.rates_to_uzs');
        $ttlSeconds = max(60, (int) config('currency.fx.cache_ttl_seconds', 21600));

        try {
            Cache::put($cacheKey, $rates, now()->addSeconds($ttlSeconds));
        } catch (Throwable $e) {
            Log::warning('CBU FX cache write failed.', ['error' => $e->getMessage()]);
        }
    }

    /**
     * @param mixed $value
     */
    private function normalizeDecimal(mixed $value): ?string
    {
        if ($value instanceof \Stringable) {
            $value = (string) $value;
        }

        if (! is_string($value) && ! is_int($value) && ! is_float($value)) {
            return null;
        }

        $string = trim((string) $value);
        if ($string === '') {
            return null;
        }

        $string = str_replace(["\u{00A0}", ' '], '', $string);
        $string = str_replace(',', '.', $string);

        if (! is_numeric($string)) {
            return null;
        }

        $number = (float) $string;
        if ($number <= 0.0) {
            return null;
        }

        return number_format($number, 6, '.', '');
    }
}
