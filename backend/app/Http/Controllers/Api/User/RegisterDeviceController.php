<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\User;

use App\Domain\Users\Actions\RegisterUserDeviceAction;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

final class RegisterDeviceController extends Controller
{
    public function __invoke(Request $request, RegisterUserDeviceAction $action): JsonResponse
    {
        $validated = $request->validate([
            'device_token' => ['required', 'string', 'min:16', 'max:255'],
            'platform' => ['nullable', Rule::in(['ios'])],
            'app_env' => ['nullable', Rule::in(['production', 'sandbox'])],
        ]);

        $data = $action->execute(
            userId: (int) $request->user()->id,
            deviceToken: (string) $validated['device_token'],
            platform: (string) ($validated['platform'] ?? 'ios'),
            appEnv: (string) ($validated['app_env'] ?? 'production'),
        );

        return response()->json([
            'data' => $data,
        ]);
    }
}
