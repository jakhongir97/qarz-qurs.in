<?php

declare(strict_types=1);

return [
    'privacy_contact_email' => env('PRIVACY_CONTACT_EMAIL'),

    'contexts' => [
        'auth' => [
            'required_documents' => ['qarz_qurs_terms'],
        ],
        'app' => [
            'required_documents' => ['qarz_qurs_terms'],
        ],
    ],

    'documents' => [
        'qarz_qurs_terms' => [
            'code' => 'qarz_qurs_terms',
            'type' => 'public_offer',
            'active' => true,
            'version' => env('LEGAL_QARZ_QURS_TERMS_VERSION', '2026-07-22'),
            'title' => 'Qarz-Qurs Terms, Privacy Notice, and Personal Data Consent',
            'acceptance_text' => 'By continuing, I confirm that I have read and agree to the Qarz-Qurs Terms, Privacy Notice, and Personal Data Consent.',
            'summary' => [
                'I agree to the Qarz-Qurs public offer and app terms.',
                'I agree that Qarz-Qurs may process my personal data, identity details, photos, and liveness data to verify identity and keep the service secure.',
                'I agree that verified information may be used for account access, transfers, payment confirmations, debts, expenses, borrow requests, support, fraud prevention, and compliance.',
            ],
            'body_format' => 'markdown',
            'body' => <<<'MARKDOWN'
# Qarz-Qurs Terms, Privacy Notice, and Personal Data Consent

By continuing, the user confirms that they have read and agree to this public offer and consent.

Qarz-Qurs may process the user's personal data to provide the service, verify identity, protect accounts, support debts, expenses, borrow requests, cash payment confirmations, future transfers, fraud prevention, support, and legal compliance.

Personal data may include phone number, legal name, date of birth, gender, PINFL or similar identification number, identity document data, profile details returned by identity providers, device and session metadata, app activity, payment/debt/expense records, and support communication.

If the user grants Contacts permission and chooses to sync, Qarz-Qurs sends normalized phone numbers from the selected device address book to find existing Qarz-Qurs users. Contact names are not uploaded by the app. Contact sync is optional and can be stopped by revoking Contacts permission in system settings.

Financial and user-provided content may include debts, expenses, balances, payment and cash-handover confirmations, group and pair membership, titles, notes, descriptions, currencies, and transaction history. Qarz-Qurs uses this information to calculate balances, coordinate participant approvals, recover pending actions, resolve disputes, and provide account history.

For identity verification, Qarz-Qurs may use third-party identity providers such as MyID. The user agrees that photos, face/liveness checks, biometric verification results, comparison scores, and related verification metadata may be collected, processed, received, stored, and used to confirm identity and authorize sensitive actions.

Qarz-Qurs may use verified identity details and liveness results for account creation, account recovery, transfer and payment confirmations, security checks, dispute handling, anti-fraud controls, and compliance checks.

Qarz-Qurs may disclose only the data needed to operate the service to identity-verification, hosting, notification, communications, currency-rate, security, and support providers acting on its behalf; to other transaction participants where needed to show a shared debt, expense, group, or confirmation; and to authorities where required by law. Qarz-Qurs does not sell personal data or use it for cross-app advertising tracking.

Qarz-Qurs protects data with access controls, encrypted network transport, and encryption for sensitive identity fields at rest. No system can guarantee absolute security, so suspected unauthorized access should be reported promptly using the contact published with this notice.

The user may request information about their data, request correction of inaccurate data, and request account deletion from the app where allowed by law and by unresolved financial obligations. Qarz-Qurs retains account and transaction records while the account is active and for the period needed for audit, financial history, dispute resolution, fraud prevention, security, or legal compliance. Data that is no longer required is deleted or de-identified according to the operator's approved retention schedule.

Qarz-Qurs may update these terms. If a new required version is published, the user must accept the new version before continuing to use protected app features.
MARKDOWN,
        ],
    ],
];
