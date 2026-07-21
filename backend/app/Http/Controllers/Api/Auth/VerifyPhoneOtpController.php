<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Auth;

use App\Domain\Auth\Actions\VerifyPhoneOtpAction;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

final class VerifyPhoneOtpController extends Controller
{
    public function __invoke(Request $request, VerifyPhoneOtpAction $action): JsonResponse
    {
        $validated = $request->validate([
            'phone' => ['required', 'string', 'max:32'],
            'otp' => ['required_without:code', 'string', 'size:6', 'regex:/^\d{6}$/'],
            'code' => ['required_without:otp', 'string', 'size:6', 'regex:/^\d{6}$/'],
        ]);

        $result = $action->execute((string) $validated['phone'], (string) ($validated['otp'] ?? $validated['code']));
        $challenge = $result['challenge'];

        return response()->json([
            'data' => [
                'phone' => $challenge->phone,
                'phone_confirmed' => true,
                'phone_confirmation_token' => $result['token'],
                'expires_at' => $challenge->expires_at->toIso8601String(),
            ],
        ]);
    }
}
