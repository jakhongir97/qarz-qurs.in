<?php

declare(strict_types=1);

namespace App\Http\Controllers\Admin\Api;

use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use SplFileObject;

final class ShowLogFileController extends Controller
{
    public function __invoke(Request $request, string $file): JsonResponse
    {
        $validated = $request->validate([
            'lines' => ['nullable', 'integer', 'min:1', 'max:1000'],
            'level' => ['nullable', 'string', 'max:20'],
            'search' => ['nullable', 'string', 'max:200'],
        ]);

        if (! preg_match('/^[A-Za-z0-9_.-]+\.log$/', $file)) {
            abort(404);
        }

        $path = storage_path('logs/'.$file);
        if (! is_file($path)) {
            abort(404);
        }

        $lines = $this->tail($path, (int) ($validated['lines'] ?? 200));
        $level = isset($validated['level']) ? strtoupper((string) $validated['level']) : null;
        $search = isset($validated['search']) ? mb_strtolower((string) $validated['search']) : null;

        $filtered = collect($lines)
            ->filter(function (array $line) use ($level, $search): bool {
                $text = $line['text'];

                if ($level !== null && ! str_contains(strtoupper($text), '.'.$level.':')) {
                    return false;
                }

                if ($search !== null && ! str_contains(mb_strtolower($text), $search)) {
                    return false;
                }

                return true;
            })
            ->map(fn (array $line): array => [
                'line' => $line['line'],
                'text' => $this->redact($line['text']),
            ])
            ->values();

        activity('admin')
            ->causedBy($request->user())
            ->event('log_file_viewed')
            ->withProperties([
                'file' => $file,
                'lines' => $validated['lines'] ?? 200,
                'level' => $level,
                'search' => $search !== null,
                'ip' => $request->ip(),
            ])
            ->log('admin.log_file.viewed');

        return response()->json([
            'data' => [
                'file' => $file,
                'lines' => $filtered,
            ],
        ]);
    }

    /**
     * @return list<array{line:int,text:string}>
     */
    private function tail(string $path, int $lines): array
    {
        $file = new SplFileObject($path, 'r');
        $file->seek(PHP_INT_MAX);

        $lastLine = $file->key();
        $start = max(0, $lastLine - $lines + 1);
        $result = [];

        $file->seek($start);
        while (! $file->eof()) {
            $text = rtrim((string) $file->current(), "\r\n");
            if ($text !== '') {
                $result[] = [
                    'line' => $file->key() + 1,
                    'text' => $text,
                ];
            }
            $file->next();
        }

        return $result;
    }

    private function redact(string $line): string
    {
        $line = preg_replace('/(Authorization:\s*Bearer\s+)[A-Za-z0-9._~+\/=-]+/i', '$1[REDACTED]', $line) ?? $line;
        $line = preg_replace('/("?(?:token|access_token|refresh_token|password|secret)"?\s*[:=]\s*")([^"]+)(")/i', '$1[REDACTED]$3', $line) ?? $line;

        return preg_replace('/(pinfl["\']?\s*[:=]\s*["\']?)(\d{5,})/i', '$1[REDACTED]', $line) ?? $line;
    }
}
