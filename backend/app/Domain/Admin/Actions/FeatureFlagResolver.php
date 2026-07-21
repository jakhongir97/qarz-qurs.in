<?php

declare(strict_types=1);

namespace App\Domain\Admin\Actions;

use App\Domain\Admin\Models\FeatureFlag;
use Illuminate\Support\Facades\Cache;
use Throwable;

final class FeatureFlagResolver
{
    public function enabled(string $key, bool $fallback): bool
    {
        try {
            return (bool) Cache::remember($this->cacheKey($key), now()->addMinute(), static function () use ($key, $fallback): bool {
                $enabled = FeatureFlag::query()
                    ->where('key', $key)
                    ->value('enabled');

                return $enabled === null ? $fallback : (bool) $enabled;
            });
        } catch (Throwable) {
            return $fallback;
        }
    }

    public function forget(string $key): void
    {
        Cache::forget($this->cacheKey($key));
    }

    private function cacheKey(string $key): string
    {
        return 'feature_flags.enabled.'.$key;
    }
}
