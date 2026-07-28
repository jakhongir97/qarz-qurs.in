<!doctype html>
<html lang="en">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <meta name="color-scheme" content="light dark">
    <title>Qarz-Qurs Support</title>
    <style>
        :root { color-scheme: light dark; font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", sans-serif; }
        body { margin: 0; background: Canvas; color: CanvasText; }
        main { width: min(680px, calc(100% - 40px)); margin: 0 auto; padding: 64px 0; }
        h1 { margin: 0 0 16px; font-size: clamp(30px, 6vw, 44px); line-height: 1.1; }
        p { max-width: 62ch; font-size: 17px; line-height: 1.6; }
        a { color: LinkText; }
    </style>
</head>
<body>
<main>
    <h1>Qarz-Qurs Support</h1>
    <p>For account, privacy, or app support, email
        <a href="mailto:{{ $contactEmail }}">{{ $contactEmail }}</a>.
    </p>
    <p>Include the phone model, iOS version, and a short description of the issue. Do not send passwords, one-time codes, passport details, or other identity documents.</p>
    <p><a href="{{ route('privacy') }}">Privacy notice</a></p>
</main>
</body>
</html>
