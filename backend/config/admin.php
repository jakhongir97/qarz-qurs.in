<?php

declare(strict_types=1);

$adminDomain = env('ADMIN_DOMAIN');

if (is_string($adminDomain)) {
    $adminDomain = trim($adminDomain);
    $adminDomain = $adminDomain === '' ? null : (parse_url($adminDomain, PHP_URL_HOST) ?: $adminDomain);
}

return [
    'domain' => $adminDomain,

    'url' => env('ADMIN_URL'),

    'permissions' => [
        'admin.database.fresh',
    ],

    'database_refresh' => [
        'allowed_environments' => ['local', 'dev'],
        'confirmation' => 'FRESH DATABASE',
    ],

    'locales' => [
        'en' => 'English',
        'ru' => 'Русский',
        'uz' => 'O‘zbekcha',
    ],

    'roles' => [
        'support' => [
            'admin.dashboard.view',
            'admin.users.view',
            'admin.obligations.view',
            'admin.cash_payments.view',
            'admin.legal_documents.view',
            'admin.feature_flags.view',
            'admin.audit_logs.view',
        ],
        'finance_admin' => [
            'admin.dashboard.view',
            'admin.users.view',
            'admin.users.view_sensitive',
            'admin.obligations.view',
            'admin.cash_payments.view',
            'admin.cash_payments.resolve_dispute',
            'admin.legal_documents.view',
            'admin.feature_flags.view',
            'admin.jobs.view',
            'admin.audit_logs.view',
            'admin.logs.view',
        ],
        'admin' => [
            'admin.dashboard.view',
            'admin.users.view',
            'admin.users.view_sensitive',
            'admin.users.status.update',
            'admin.obligations.view',
            'admin.cash_payments.view',
            'admin.cash_payments.resolve_dispute',
            'admin.legal_documents.view',
            'admin.legal_documents.update',
            'admin.feature_flags.view',
            'admin.feature_flags.update',
            'admin.jobs.view',
            'admin.audit_logs.view',
            'admin.logs.view',
        ],
        'super_admin' => ['*'],
    ],

    'feature_flags' => [
        'payments.direct_cash_enabled' => [
            'name' => 'Cash payments',
            'description' => 'Allows ledger cash payment requests and receiver confirmation.',
            'config_path' => 'payments.features.direct_enabled',
            'default' => true,
        ],
        'obligations.consolidation.enabled' => [
            'name' => 'Pair obligation consolidation',
            'description' => 'Allows pair users to request a replacement obligation for selected open obligations.',
            'config_path' => 'obligations.consolidation.enabled',
            'default' => false,
        ],
        'obligations.legalization.pair_required' => [
            'name' => 'Pair legal evidence required',
            'description' => 'Requires legal evidence mode for new pair debts and expenses instead of letting users opt in.',
            'config_path' => 'obligations.legalization.pair_required',
            'default' => false,
        ],
        'obligations.netting.pair_same_currency_enabled' => [
            'name' => 'Pair same-currency netting',
            'description' => 'Automatically nets opposite open obligations inside pair scopes when currencies match.',
            'config_path' => 'obligations.netting.pair_same_currency_enabled',
            'default' => true,
        ],
        'obligations.netting.group_same_currency_enabled' => [
            'name' => 'Group same-currency netting',
            'description' => 'Automatically nets opposite open obligations inside group scopes when currencies match.',
            'config_path' => 'obligations.netting.group_same_currency_enabled',
            'default' => false,
        ],
        'payments.p2p_enabled' => [
            'name' => 'P2P bank transfer payments',
            'description' => 'Reserved for future bank-backed P2P money movement after a banking contract exists.',
            'default' => false,
        ],
    ],
];
