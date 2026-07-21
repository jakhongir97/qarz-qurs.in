<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Payments\CashPaymentRequests;

use App\Domain\Payments\Actions\DisputeCashPaymentRequestAction;
use App\Domain\Payments\Models\CashPaymentRequest;
use App\Domain\Payments\Support\CashPaymentRequestFormatter;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

final class DisputeCashPaymentRequestController extends Controller
{
    public function __invoke(
        Request $request,
        CashPaymentRequest $cashPaymentRequest,
        DisputeCashPaymentRequestAction $action,
    ): JsonResponse {
        $validated = $request->validate([
            'reason' => ['nullable', 'string', 'max:255'],
        ]);

        $updated = $action->execute(
            cashPaymentRequest: $cashPaymentRequest,
            actorId: (int) $request->user()->id,
            reason: $validated['reason'] ?? null,
        );

        return response()->json(['data' => CashPaymentRequestFormatter::format($updated)]);
    }
}
