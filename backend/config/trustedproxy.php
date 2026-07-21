<?php

$proxies = trim((string) env('TRUSTED_PROXIES', ''));

return [
    // An empty array disables Laravel's cloud-host implicit trust-all fallback.
    'proxies' => $proxies === '' ? [] : $proxies,
];
