<?php

declare(strict_types=1);

return [
    'default_code' => env('CURRENCY_DEFAULT_CODE', 'UZS'),

    /*
    |--------------------------------------------------------------------------
    | FX Provider
    |--------------------------------------------------------------------------
    |
    | provider:
    | - cbu: fetch public daily rates from Central Bank of Uzbekistan
    | - static: use fallback static rate only
    |
    */
    'fx' => [
        'provider' => env('CURRENCY_FX_PROVIDER', 'cbu'),
        'timeout_seconds' => (int) env('CURRENCY_FX_TIMEOUT_SECONDS', 4),
        'cache_ttl_seconds' => (int) env('CURRENCY_FX_CACHE_TTL_SECONDS', 21600),
        'cache_key_rates_to_uzs' => env(
            'CURRENCY_FX_CACHE_KEY_RATES_TO_UZS',
            env('CURRENCY_FX_CACHE_KEY_USD_TO_UZS', 'currency.fx.rates_to_uzs')
        ),

        'cbu' => [
            'json_url' => env('CURRENCY_CBU_JSON_URL', 'https://cbu.uz/en/arkhiv-kursov-valyut/json/'),
        ],
    ],

    // Static fallback rates to UZS used when provider is disabled/unavailable.
    // Meaning: 1 CUR = N UZS.
    'rates' => [
        'usd_to_uzs' => env('CURRENCY_RATE_USD_TO_UZS', '12700'),
        'fallback_to_uzs' => [
            'USD' => env('CURRENCY_RATE_USD_TO_UZS', '12700'),
        ],
    ],
];
