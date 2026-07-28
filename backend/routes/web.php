<?php

use Illuminate\Http\Request;
use Illuminate\Support\Facades\Route;
use Illuminate\Support\Str;

Route::get('/', function () {
    return view('welcome');
});

Route::get('/privacy', static function () {
    $document = (array) config('legal.documents.qarz_qurs_terms', []);
    $body = trim((string) ($document['body'] ?? ''));

    abort_if($body === '', 503, 'Privacy notice is not configured.');

    return response()->view('privacy', [
        'title' => (string) ($document['title'] ?? 'Qarz-Qurs Privacy Notice'),
        'version' => (string) ($document['version'] ?? ''),
        'content' => Str::markdown($body, [
            'html_input' => 'strip',
            'allow_unsafe_links' => false,
        ]),
        'contactEmail' => trim((string) config('legal.privacy_contact_email', '')),
    ])->header('Cache-Control', 'public, max-age=300');
})->name('privacy');

Route::get('/support', static function () {
    $contactEmail = trim((string) config('legal.privacy_contact_email', ''));

    abort_if($contactEmail === '', 503, 'Support contact is not configured.');

    return response()->view('support', [
        'contactEmail' => $contactEmail,
    ])->header('Cache-Control', 'public, max-age=300');
})->name('support');

$adminDomain = trim((string) config('admin.domain', ''));

if ($adminDomain !== '') {
    Route::domain($adminDomain)->group(base_path('routes/admin.php'));

    Route::get('/admin/{adminPath?}', static function (Request $request, ?string $adminPath = null) use ($adminDomain) {
        $adminBaseUrl = rtrim((string) config('admin.url', ''), '/');

        if ($adminBaseUrl === '') {
            $scheme = parse_url((string) config('app.url'), PHP_URL_SCHEME) ?: $request->getScheme();
            $adminBaseUrl = $scheme.'://'.$adminDomain;
        }

        $target = $adminBaseUrl.'/'.ltrim((string) $adminPath, '/');

        if ($request->getQueryString() !== null) {
            $target .= '?'.$request->getQueryString();
        }

        return redirect()->away($target);
    })->where('adminPath', '.*');
} else {
    Route::prefix('/admin')->group(base_path('routes/admin.php'));
}

Route::get('/login', static fn () => redirect()->route('admin.login'))->name('login');
