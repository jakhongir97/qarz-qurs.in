<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\User;

use App\Domain\Users\Actions\UnregisterUserDeviceAction;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

final class UnregisterDeviceController extends Controller
{
    public function __invoke(Request $request, UnregisterUserDeviceAction $action): JsonResponse
    {
        $validated = $request->validate([
            'device_token' => ['required', 'string', 'min:16', 'max:255'],
        ]);

        $result = $action->execute(
            userId: (int) $request->user()->id,
            deviceToken: (string) $validated['device_token'],
        );

        return response()->json([
            'data' => $result,
        ]);
    }
}
