<?php

declare(strict_types=1);

namespace App\Domain\Admin\Actions;

use App\Domain\Admin\Models\FeatureFlag;
use Illuminate\Support\Arr;

final class SyncFeatureFlagsAction
{
    /**
     * @return list<FeatureFlag>
     */
    public function execute(): array
    {
        $flags = [];

        foreach ((array) config('admin.feature_flags', []) as $key => $definition) {
            $default = $this->defaultEnabled((array) $definition);

            /** @var FeatureFlag $flag */
            $flag = FeatureFlag::query()->firstOrNew(['key' => (string) $key]);

            $flag->name = (string) Arr::get($definition, 'name', $key);
            $flag->description = Arr::get($definition, 'description');
            $flag->default_enabled = $default;
            $flag->metadata = [
                'config_path' => Arr::get($definition, 'config_path'),
            ];

            if (! $flag->exists) {
                $flag->enabled = $default;
            }

            $flag->save();
            $flags[] = $flag->refresh();
        }

        return $flags;
    }

    /**
     * @param  array<string, mixed>  $definition
     */
    private function defaultEnabled(array $definition): bool
    {
        $default = (bool) ($definition['default'] ?? false);
        $configPath = $definition['config_path'] ?? null;

        if (! is_string($configPath) || $configPath === '') {
            return $default;
        }

        return filter_var(config($configPath, $default), FILTER_VALIDATE_BOOL);
    }
}
