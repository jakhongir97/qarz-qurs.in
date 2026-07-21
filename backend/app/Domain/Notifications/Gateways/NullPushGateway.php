<?php

declare(strict_types=1);

namespace App\Domain\Notifications\Gateways;

use App\Domain\Notifications\Contracts\PushGateway;
use App\Domain\Users\Models\UserDevice;

final class NullPushGateway implements PushGateway
{
    public function send(UserDevice $device, array $message): array
    {
        return [
            'success' => true,
            'status' => null,
            'reason' => null,
            'deactivate' => false,
        ];
    }
}
