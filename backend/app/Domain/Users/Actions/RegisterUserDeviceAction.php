<?php

declare(strict_types=1);

namespace App\Domain\Users\Actions;

use App\Domain\Users\Models\UserDevice;

final class RegisterUserDeviceAction
{
    /**
     * @return array<string, mixed>
     */
    public function execute(
        int $userId,
        string $deviceToken,
        string $platform = 'ios',
        string $appEnv = 'production',
    ): array {
        $normalizedToken = trim(str_replace(' ', '', $deviceToken));

        /** @var UserDevice $device */
        $device = UserDevice::query()->firstOrNew([
            'device_token' => $normalizedToken,
        ]);

        $device->user_id = $userId;
        $device->platform = $platform;
        $device->app_env = $appEnv;
        $device->is_active = true;
        $device->last_seen_at = now();
        $device->save();

        return [
            'id' => (int) $device->id,
            'platform' => (string) $device->platform,
            'app_env' => (string) $device->app_env,
            'is_active' => (bool) $device->is_active,
            'last_seen_at' => $device->last_seen_at?->toIso8601String(),
        ];
    }
}
