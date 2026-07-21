<?php

declare(strict_types=1);

return [
    /*
    |--------------------------------------------------------------------------
    | Push Driver
    |--------------------------------------------------------------------------
    |
    | Supported: "null", "apns"
    |
    */
    'driver' => env('PUSH_DRIVER', 'null'),

    'apns' => [
        'topic' => env('APNS_TOPIC'),
        'team_id' => env('APNS_TEAM_ID'),
        'key_id' => env('APNS_KEY_ID'),
        'private_key' => env('APNS_PRIVATE_KEY'),
        'host' => env('APNS_HOST', 'https://api.push.apple.com'),
        'sandbox_host' => env('APNS_SANDBOX_HOST', 'https://api.sandbox.push.apple.com'),
    ],
];
