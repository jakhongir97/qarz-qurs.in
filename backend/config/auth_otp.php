<?php

declare(strict_types=1);

return [
    'expires_minutes' => (int) env('AUTH_OTP_EXPIRES_MINUTES', 10),
    'resend_cooldown_seconds' => (int) env('AUTH_OTP_RESEND_COOLDOWN_SECONDS', 60),
    'max_attempts' => (int) env('AUTH_OTP_MAX_ATTEMPTS', 5),

    // HTTPS webhook contract: {phone, code, sender, purpose}. Never logs the code.
    'delivery' => [
        'url' => env('AUTH_OTP_DELIVERY_URL'),
        'token' => env('AUTH_OTP_DELIVERY_TOKEN'),
        'sender' => env('AUTH_OTP_DELIVERY_SENDER', 'Qarz-Qurs'),
        'timeout_seconds' => (int) env('AUTH_OTP_DELIVERY_TIMEOUT_SECONDS', 10),
    ],

    'rate_limits' => [
        'request' => [
            'ip_per_minute' => (int) env('AUTH_OTP_REQUEST_IP_PER_MINUTE', 10),
            'phone_per_hour' => (int) env('AUTH_OTP_REQUEST_PHONE_PER_HOUR', 6),
        ],
        'verify' => [
            'ip_per_minute' => (int) env('AUTH_OTP_VERIFY_IP_PER_MINUTE', 30),
            'phone_per_minute' => (int) env('AUTH_OTP_VERIFY_PHONE_PER_MINUTE', 10),
        ],
    ],

    // ponytail: Fixed codes are only valid outside production and for this explicit allowlist.
    'fixed_code' => env('AUTH_OTP_FIXED_CODE'),
    'fixed_code_phones' => array_values(array_filter(array_map(
        'trim',
        explode(',', (string) env('AUTH_OTP_FIXED_CODE_PHONES', ''))
    ))),
];
