<?php

declare(strict_types=1);

namespace App\Http\Controllers\Admin\Api;

use App\Domain\Admin\Actions\FeatureFlagResolver;
use App\Domain\Admin\Actions\FormatFeatureFlagAction;
use App\Domain\Admin\Actions\SyncFeatureFlagsAction;
use App\Domain\Admin\Models\FeatureFlag;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

final class UpdateFeatureFlagController extends Controller
{
    public function __invoke(
        Request $request,
        string $featureFlag,
        SyncFeatureFlagsAction $syncFeatureFlags,
        FeatureFlagResolver $featureFlagResolver,
        FormatFeatureFlagAction $formatFeatureFlag,
    ): JsonResponse {
        $validated = $request->validate([
            'enabled' => ['required', 'boolean'],
            'reason' => ['nullable', 'string', 'max:1000'],
        ]);

        $syncFeatureFlags->execute();

        /** @var FeatureFlag $flag */
        $flag = FeatureFlag::query()
            ->where('key', $featureFlag)
            ->firstOrFail();

        $oldEnabled = $flag->enabled;

        $flag->forceFill([
            'enabled' => (bool) $validated['enabled'],
            'updated_by' => $request->user()->id,
        ])->save();

        $featureFlagResolver->forget($flag->key);

        activity('admin')
            ->causedBy($request->user())
            ->performedOn($flag)
            ->event('feature_flag_updated')
            ->withProperties([
                'key' => $flag->key,
                'old_enabled' => $oldEnabled,
                'new_enabled' => $flag->enabled,
                'reason' => $validated['reason'] ?? null,
                'ip' => $request->ip(),
            ])
            ->log('admin.feature_flag.updated');

        return response()->json(['data' => $formatFeatureFlag->execute($flag)]);
    }
}
