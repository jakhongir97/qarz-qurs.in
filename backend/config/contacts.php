<?php

declare(strict_types=1);

return [
    'invite_expires_days' => (int) env('CONTACT_INVITE_EXPIRES_DAYS', 7),
    'invite_retention_days' => (int) env('CONTACT_INVITE_RETENTION_DAYS', 30),
];
