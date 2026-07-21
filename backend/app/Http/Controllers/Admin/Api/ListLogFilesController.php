<?php

declare(strict_types=1);

namespace App\Http\Controllers\Admin\Api;

use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Facades\File;

final class ListLogFilesController extends Controller
{
    public function __invoke(): JsonResponse
    {
        $files = collect(File::files(storage_path('logs')))
            ->filter(fn ($file): bool => $file->isFile() && str_ends_with($file->getFilename(), '.log'))
            ->map(fn ($file): array => [
                'name' => $file->getFilename(),
                'size' => $file->getSize(),
                'modified_at' => date(DATE_ATOM, $file->getMTime()),
            ])
            ->sortByDesc('modified_at')
            ->values();

        return response()->json(['data' => $files]);
    }
}
