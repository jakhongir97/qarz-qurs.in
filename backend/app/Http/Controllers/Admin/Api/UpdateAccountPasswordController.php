<?php

declare(strict_types=1);

namespace App\Http\Controllers\Admin\Api;

use App\Domain\Users\Models\User;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Str;
use Illuminate\Validation\Rules\Password;
use Illuminate\Validation\ValidationException;

final class UpdateAccountPasswordController extends Controller
{
    public function __invoke(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'current_password' => ['required', 'string'],
            'password' => [
                'required',
                'string',
                'confirmed',
                Password::min(16)
                    ->mixedCase()
                    ->numbers()
                    ->symbols(),
            ],
        ]);

        /** @var User $user */
        $user = $request->user();

        if (! is_string($user->password) || ! Hash::check((string) $validated['current_password'], $user->password)) {
            throw ValidationException::withMessages([
                'current_password' => __('admin.js.account.current_password_invalid'),
            ]);
        }

        $user->forceFill([
            'password' => Hash::make((string) $validated['password']),
            'remember_token' => Str::random(60),
        ])->save();

        if ($request->hasSession()) {
            $request->session()->regenerate();
        }

        activity('admin')
            ->causedBy($user)
            ->performedOn($user)
            ->event('admin_password_changed')
            ->withProperties([
                'ip' => $request->ip(),
            ])
            ->log('admin.password.changed');

        return response()->json([
            'message' => __('admin.js.account.password_updated'),
        ]);
    }
}
