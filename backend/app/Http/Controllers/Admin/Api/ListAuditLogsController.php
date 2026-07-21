<?php

declare(strict_types=1);

namespace App\Http\Controllers\Admin\Api;

use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Spatie\Activitylog\Models\Activity;

final class ListAuditLogsController extends Controller
{
    public function __invoke(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'log_name' => ['nullable', 'string', 'max:100'],
            'event' => ['nullable', 'string', 'max:100'],
            'per_page' => ['nullable', 'integer', 'min:1', 'max:100'],
        ]);

        $logs = Activity::query()
            ->when(isset($validated['log_name']), fn ($query) => $query->where('log_name', $validated['log_name']))
            ->when(isset($validated['event']), fn ($query) => $query->where('event', $validated['event']))
            ->latest('id')
            ->paginate((int) ($validated['per_page'] ?? 50));

        $logs->getCollection()->transform(fn (Activity $activity): array => [
            'id' => $activity->id,
            'log_name' => $activity->log_name,
            'event' => $activity->event,
            'description' => $activity->description,
            'subject_type' => $activity->subject_type,
            'subject_id' => $activity->subject_id,
            'causer_type' => $activity->causer_type,
            'causer_id' => $activity->causer_id,
            'properties' => $activity->properties,
            'created_at' => $activity->created_at?->toIso8601String(),
        ]);

        return response()->json($logs);
    }
}
