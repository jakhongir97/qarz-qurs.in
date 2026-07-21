<?php

return [

    /*
    |--------------------------------------------------------------------------
    | Third Party Services
    |--------------------------------------------------------------------------
    |
    | This file is for storing the credentials for third party services such
    | as Mailgun, Postmark, AWS and more. This file provides the de facto
    | location for this type of information, allowing packages to have
    | a conventional file to locate the various service credentials.
    |
    */

    'postmark' => [
        'key' => env('POSTMARK_API_KEY'),
    ],

    'resend' => [
        'key' => env('RESEND_API_KEY'),
    ],

    'ses' => [
        'key' => env('AWS_ACCESS_KEY_ID'),
        'secret' => env('AWS_SECRET_ACCESS_KEY'),
        'region' => env('AWS_DEFAULT_REGION', 'us-east-1'),
    ],

    'slack' => [
        'notifications' => [
            'bot_user_oauth_token' => env('SLACK_BOT_USER_OAUTH_TOKEN'),
            'channel' => env('SLACK_BOT_USER_DEFAULT_CHANNEL'),
        ],
    ],

    'myid' => [
        'driver' => env('MYID_DRIVER', 'null'),
        'environment' => env('MYID_ENVIRONMENT', 'debug'),
        'base_url' => env('MYID_BASE_URL', 'https://api.devmyid.uz'),
        'client_id' => env('MYID_CLIENT_ID'),
        'client_secret' => env('MYID_CLIENT_SECRET'),
        'client_hash_id' => env('MYID_CLIENT_HASH_ID'),
        'client_hash' => env('MYID_CLIENT_HASH'),
        'timeout' => env('MYID_TIMEOUT_SECONDS', 15),
        'log_responses' => env('MYID_LOG_RESPONSES', false),
    ],

];
