<?php

declare(strict_types=1);

namespace App\Domain\Notifications\Contracts;

use App\Domain\Users\Models\UserDevice;

interface PushGateway
{
    /**
     * @param array<string, mixed> $message
     * @return array{success: bool, status: int|null, reason: string|null, deactivate: bool}
     */
    public function send(UserDevice $device, array $message): array;
}
