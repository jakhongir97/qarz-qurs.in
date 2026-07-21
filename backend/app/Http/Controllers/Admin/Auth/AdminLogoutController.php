<?php

declare(strict_types=1);

namespace App\Http\Controllers\Admin\Auth;

use App\Http\Controllers\Controller;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;

final class AdminLogoutController extends Controller
{
    public function __invoke(Request $request): RedirectResponse
    {
        if ($request->user() !== null) {
            activity('admin')
                ->causedBy($request->user())
                ->event('admin_logout')
                ->withProperties([
                    'ip' => $request->ip(),
                ])
                ->log('admin.logout');
        }

        Auth::logout();

        $request->session()->invalidate();
        $request->session()->regenerateToken();

        return redirect()->route('admin.login');
    }
}
