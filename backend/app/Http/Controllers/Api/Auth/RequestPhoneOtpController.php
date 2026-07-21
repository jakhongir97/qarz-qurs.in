<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Auth;

use App\Domain\Auth\Actions\RequestPhoneOtpAction;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

final class RequestPhoneOtpController extends Controller
{
    public function __invoke(Request $request, RequestPhoneOtpAction $action): JsonResponse
    {
        $validated = $request->validate([
            'phone' => ['required', 'string', 'max:32'],
        ]);

        $challenge = $action->execute((string) $validated['phone']);

        return response()->json([
            'data' => [
                'phone' => $challenge->phone,
                'expires_at' => $challenge->expires_at->toIso8601String(),
            ],
        ], 201);
    }
}
