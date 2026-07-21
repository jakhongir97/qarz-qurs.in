<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Pairs;

use App\Domain\Pairs\Actions\ListPairsAction;
use App\Domain\Shared\Support\PaginatorResponse;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

final class ListPairsController extends Controller
{
    public function __invoke(Request $request, ListPairsAction $action): JsonResponse
    {
        $validated = $request->validate([
            'per_page' => ['sometimes', 'integer', 'min:1', 'max:100'],
        ]);

        $actorId = (int) $request->user()->getKey();
        $perPage = (int) ($validated['per_page'] ?? 20);
        $pairs = $action->execute($actorId, $perPage);

        return response()->json(PaginatorResponse::format($pairs));
    }
}
