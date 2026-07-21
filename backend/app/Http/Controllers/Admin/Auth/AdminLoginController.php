<?php

declare(strict_types=1);

namespace App\Http\Controllers\Admin\Auth;

use App\Domain\Users\Enums\UserStatusEnum;
use App\Domain\Users\Models\User;
use App\Http\Controllers\Controller;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;

final class AdminLoginController extends Controller
{
    public function __invoke(Request $request): RedirectResponse
    {
        $validated = $request->validate([
            'phone' => ['required', 'string', 'max:32'],
            'password' => ['required', 'string', 'max:255'],
        ], [
            'phone.required' => __('admin.auth.phone_required'),
            'password.required' => __('admin.auth.password_required'),
        ]);

        $this->ensureIsNotRateLimited($request);

        if (! Auth::attempt([
            'phone' => $validated['phone'],
            'password' => $validated['password'],
        ], (bool) $request->boolean('remember'))) {
            RateLimiter::hit($this->throttleKey($request));

            throw ValidationException::withMessages([
                'phone' => __('admin.auth.invalid_credentials'),
            ]);
        }

        /** @var User $user */
        $user = Auth::user();

        if ($user->status !== UserStatusEnum::ACTIVE || ! $user->can('admin.dashboard.view')) {
            Auth::logout();

            $request->session()->invalidate();
            $request->session()->regenerateToken();

            RateLimiter::hit($this->throttleKey($request));

            throw ValidationException::withMessages([
                'phone' => __('admin.auth.forbidden'),
            ]);
        }

        RateLimiter::clear($this->throttleKey($request));
        $request->session()->regenerate();

        activity('admin')
            ->causedBy($user)
            ->event('admin_login')
            ->withProperties([
                'ip' => $request->ip(),
            ])
            ->log('admin.login');

        return redirect()->intended(route('admin.dashboard'));
    }

    private function ensureIsNotRateLimited(Request $request): void
    {
        if (! RateLimiter::tooManyAttempts($this->throttleKey($request), 5)) {
            return;
        }

        $seconds = RateLimiter::availableIn($this->throttleKey($request));

        throw ValidationException::withMessages([
            'phone' => __('admin.auth.throttled', [
                'seconds' => $seconds,
            ]),
        ]);
    }

    private function throttleKey(Request $request): string
    {
        return Str::lower((string) $request->input('phone')).'|'.$request->ip();
    }
}
