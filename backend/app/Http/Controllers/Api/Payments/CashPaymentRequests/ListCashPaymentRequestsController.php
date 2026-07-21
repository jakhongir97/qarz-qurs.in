<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Payments\CashPaymentRequests;

use App\Domain\Payments\Actions\ListUserCashPaymentRequestsAction;
use App\Domain\Shared\Support\PaginatorResponse;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

final class ListCashPaymentRequestsController extends Controller
{
    public function __invoke(Request $request, ListUserCashPaymentRequestsAction $action): JsonResponse
    {
        $validated = $request->validate([
            'per_page' => ['sometimes', 'integer', 'min:1', 'max:100'],
        ]);

        $requests = $action->execute(
            userId: (int) $request->user()->getKey(),
            perPage: (int) ($validated['per_page'] ?? 20),
        );

        return response()->json(PaginatorResponse::format($requests));
    }
}
