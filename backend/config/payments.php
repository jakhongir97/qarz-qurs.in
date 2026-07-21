<?php

declare(strict_types=1);

return [
    'features' => [
        'direct_enabled' => filter_var(env('PAYMENTS_DIRECT_ENABLED', false), FILTER_VALIDATE_BOOL),
    ],

    'cash_requests' => [
        'expires_minutes' => max((int) env('PAYMENTS_CASH_REQUEST_EXPIRES_MINUTES', 1440), 1),
    ],

    'review_ttl_seconds' => max((int) env('PAYMENTS_REVIEW_TTL_SECONDS', 300), 1),
];
