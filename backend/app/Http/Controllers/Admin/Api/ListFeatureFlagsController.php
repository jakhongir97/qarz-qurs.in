<?php

declare(strict_types=1);

namespace App\Http\Controllers\Admin\Api;

use App\Domain\Admin\Actions\FormatFeatureFlagAction;
use App\Domain\Admin\Actions\SyncFeatureFlagsAction;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;

final class ListFeatureFlagsController extends Controller
{
    public function __invoke(
        SyncFeatureFlagsAction $syncFeatureFlags,
        FormatFeatureFlagAction $formatFeatureFlag,
    ): JsonResponse {
        $flags = collect($syncFeatureFlags->execute())
            ->sortBy('key')
            ->map(fn ($flag): array => $formatFeatureFlag->execute($flag))
            ->values();

        return response()->json(['data' => $flags]);
    }
}
