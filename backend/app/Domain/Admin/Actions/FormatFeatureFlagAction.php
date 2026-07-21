<?php

declare(strict_types=1);

namespace App\Domain\Admin\Actions;

use App\Domain\Admin\Models\FeatureFlag;

final class FormatFeatureFlagAction
{
    /**
     * @return array<string, mixed>
     */
    public function execute(FeatureFlag $flag): array
    {
        return [
            'key' => $flag->key,
            'name' => $this->translation($flag->key.'.name', $flag->name),
            'description' => $this->translation($flag->key.'.description', $flag->description),
            'enabled' => $flag->enabled,
            'default_enabled' => $flag->default_enabled,
            'metadata' => $flag->metadata,
            'updated_by' => $flag->updated_by,
            'updated_at' => $flag->updated_at?->toIso8601String(),
        ];
    }

    private function translation(string $key, ?string $fallback): ?string
    {
        $translationKey = 'admin.feature_flags.'.$key;
        $translated = __($translationKey);

        return $translated === $translationKey ? $fallback : (string) $translated;
    }
}
