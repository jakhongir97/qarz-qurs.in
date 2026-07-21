<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Activity;

use App\Domain\ActivityExports\Actions\ExportActivityCsvAction;
use App\Http\Controllers\Controller;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;
use Symfony\Component\HttpFoundation\StreamedResponse;

final class ExportActivityCsvController extends Controller
{
    public function __construct(
        private readonly ExportActivityCsvAction $action,
    ) {
    }

    public function __invoke(Request $request): StreamedResponse
    {
        $rules = [
            'context_type' => ['nullable', 'required_with:context_id', 'string', Rule::in(['pair', 'group', 'bundle'])],
            'context_id' => ['nullable', 'required_with:context_type', 'integer', 'min:1'],
            'date_from' => ['nullable', 'date_format:Y-m-d'],
            'date_to' => ['nullable', 'date_format:Y-m-d'],
        ];
        if ($request->filled('date_from')) {
            $rules['date_to'][] = 'after_or_equal:date_from';
        }

        $validated = $request->validate($rules);
        $userId = (int) $request->user()->getKey();
        $this->action->ensureContextIsAccessible($userId, $validated);

        return response()->streamDownload(
            fn () => $this->action->execute($userId, $validated),
            'qarz-qurs-activity-'.now()->format('Ymd-His').'.csv',
            [
                'Content-Type' => 'text/csv; charset=UTF-8',
                'Cache-Control' => 'private, no-store',
                'X-Content-Type-Options' => 'nosniff',
            ],
        );
    }
}
