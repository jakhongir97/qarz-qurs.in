<?php

declare(strict_types=1);

return [
    'cash_handover_timeout_hours' => (int) env('BORROW_REQUEST_CASH_HANDOVER_TIMEOUT_HOURS', 24),
];
