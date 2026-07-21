<!doctype html>
<html lang="{{ str_replace('_', '-', app()->getLocale()) }}">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>{{ __('admin.auth.title') }}</title>
    <link rel="icon" href="{{ asset('images/admin-logo.svg') }}" type="image/svg+xml">
    @vite(['resources/css/admin.css'])
</head>
<body class="login-body">
    <main class="login-page">
        <section class="login-panel">
            <div class="brand login-brand">
                <span class="brand-mark" aria-hidden="true">
                    <img src="{{ asset('images/admin-logo.svg') }}" alt="">
                </span>
                <div>
                    <strong>Qarz-Qurs</strong>
                    <span>{{ __('admin.brand.section') }}</span>
                </div>
            </div>

            <h1>{{ __('admin.auth.heading') }}</h1>
            <p>{{ __('admin.auth.subtitle') }}</p>

            <form method="GET" action="{{ route('admin.login') }}" class="locale-form">
                <label for="locale">{{ __('admin.language.label') }}</label>
                <select id="locale" name="locale" onchange="this.form.submit()">
                    @foreach (config('admin.locales') as $locale => $label)
                        <option value="{{ $locale }}" @selected(app()->getLocale() === $locale)>{{ $label }}</option>
                    @endforeach
                </select>
            </form>

            @if ($errors->any())
                <div class="notice login-notice">
                    {{ $errors->first() }}
                </div>
            @endif

            <form method="POST" action="{{ route('admin.login.store') }}" class="login-form">
                @csrf

                <label>
                    {{ __('admin.auth.phone') }}
                    <input name="phone" value="{{ old('phone') }}" autocomplete="username" inputmode="tel" required autofocus>
                </label>

                <label>
                    {{ __('admin.auth.password') }}
                    <input name="password" type="password" autocomplete="current-password" required>
                </label>

                <label class="check-row">
                    <input name="remember" type="checkbox" value="1">
                    <span>{{ __('admin.auth.remember') }}</span>
                </label>

                <button type="submit">{{ __('admin.auth.login') }}</button>
            </form>
        </section>
    </main>
</body>
</html>
