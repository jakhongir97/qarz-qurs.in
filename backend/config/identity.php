<?php

return [
    // Must remain stable across deployments; changing it requires rebuilding every PINFL lookup hash.
    'lookup_key' => env('IDENTITY_LOOKUP_KEY'),

    // Short-lived opaque capability used to complete the exact server-created MyID session.
    'completion_token_ttl_seconds' => (int) env('MYID_COMPLETION_TOKEN_TTL_SECONDS', 600),

    'rate_limits' => [
        'session' => [
            'ip_per_minute' => (int) env('MYID_SESSION_IP_PER_MINUTE', 10),
            'phone_per_hour' => (int) env('MYID_SESSION_PHONE_PER_HOUR', 5),
        ],
        'complete' => [
            'ip_per_minute' => (int) env('MYID_COMPLETE_IP_PER_MINUTE', 20),
            'verification_per_minute' => (int) env('MYID_COMPLETE_VERIFICATION_PER_MINUTE', 5),
        ],
    ],
];
