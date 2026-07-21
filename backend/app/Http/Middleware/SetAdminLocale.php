<?php

declare(strict_types=1);

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\App;
use Symfony\Component\HttpFoundation\Response;

final class SetAdminLocale
{
    public function handle(Request $request, Closure $next): Response
    {
        $supported = array_keys((array) config('admin.locales', []));
        $fallback = in_array(config('app.locale'), $supported, true)
            ? (string) config('app.locale')
            : 'en';

        $requested = $request->query('locale', $request->query('lang'));
        if (is_string($requested) && in_array($requested, $supported, true)) {
            $request->session()->put('admin_locale', $requested);
        }

        $locale = (string) $request->session()->get('admin_locale', $fallback);
        if (! in_array($locale, $supported, true)) {
            $locale = $fallback;
        }

        App::setLocale($locale);

        return $next($request);
    }
}
