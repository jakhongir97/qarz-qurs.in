<?php

declare(strict_types=1);

return [
    'netting' => [
        // Pair reciprocal netting is enabled by default.
        'pair_same_currency_enabled' => filter_var(
            env('OBLIGATIONS_PAIR_AUTO_NET_ENABLED', true),
            FILTER_VALIDATE_BOOL
        ),
        // Group reciprocal netting is disabled by default for safe rollout.
        'group_same_currency_enabled' => filter_var(
            env('OBLIGATIONS_GROUP_AUTO_NET_ENABLED', false),
            FILTER_VALIDATE_BOOL
        ),
    ],

    'consolidation' => [
        'enabled' => filter_var(env('OBLIGATION_CONSOLIDATION_ENABLED', false), FILTER_VALIDATE_BOOL),
        'pending_timeout_hours' => (int) env('OBLIGATION_CONSOLIDATION_PENDING_TIMEOUT_HOURS', 72),
    ],

    'legalization' => [
        'pair_required' => filter_var(env('OBLIGATIONS_PAIR_LEGALIZATION_REQUIRED', false), FILTER_VALIDATE_BOOL),
    ],
];
