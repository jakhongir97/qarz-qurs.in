<?php

declare(strict_types=1);

namespace App\Domain\Users\Actions;

use App\Domain\Users\Models\UserDevice;

final class UnregisterUserDeviceAction
{
    /**
     * @return array{success: bool}
     */
    public function execute(int $userId, string $deviceToken): array
    {
        $normalizedToken = trim(str_replace(' ', '', $deviceToken));

        $updated = UserDevice::query()
            ->where('user_id', $userId)
            ->where('device_token', $normalizedToken)
            ->update([
                'is_active' => false,
                'last_seen_at' => now(),
            ]);

        return [
            'success' => $updated > 0,
        ];
    }
}
