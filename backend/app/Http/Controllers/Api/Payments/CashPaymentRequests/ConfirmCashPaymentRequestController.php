<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Payments\CashPaymentRequests;

use App\Domain\Payments\Actions\ConfirmCashPaymentRequestAction;
use App\Domain\Payments\Models\CashPaymentRequest;
use App\Domain\Payments\Support\CashPaymentRequestFormatter;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

final class ConfirmCashPaymentRequestController extends Controller
{
    public function __invoke(
        Request $request,
        CashPaymentRequest $cashPaymentRequest,
        ConfirmCashPaymentRequestAction $action,
    ): JsonResponse {
        $updated = $action->execute(
            cashPaymentRequest: $cashPaymentRequest,
            actorId: (int) $request->user()->id,
        );

        return response()->json(['data' => CashPaymentRequestFormatter::format($updated)]);
    }
}
