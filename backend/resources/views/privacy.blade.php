<!doctype html>
<html lang="en">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <meta name="color-scheme" content="light dark">
    <title>{{ $title }}</title>
    <style>
        :root { color-scheme: light dark; font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", sans-serif; }
        body { margin: 0; background: Canvas; color: CanvasText; }
        main { width: min(760px, calc(100% - 40px)); margin: 0 auto; padding: 48px 0 72px; }
        article { font-size: 17px; line-height: 1.65; }
        h1 { margin: 0 0 12px; font-size: clamp(30px, 6vw, 44px); line-height: 1.1; }
        h2 { margin-top: 32px; font-size: 22px; line-height: 1.25; }
        p, li { max-width: 70ch; }
        .meta { margin-bottom: 36px; color: GrayText; }
        .contact { margin-top: 40px; padding: 20px; border: 1px solid color-mix(in srgb, CanvasText 18%, transparent); border-radius: 16px; }
        a { color: LinkText; }
    </style>
</head>
<body>
<main>
    <h1>{{ $title }}</h1>
    @if ($version !== '')
        <p class="meta">Version {{ $version }}</p>
    @endif

    <article>{!! $content !!}</article>

    <section class="contact" aria-labelledby="privacy-contact-heading">
        <h2 id="privacy-contact-heading">Privacy contact</h2>
        @if ($contactEmail !== '')
            <p><a href="mailto:{{ $contactEmail }}">{{ $contactEmail }}</a></p>
        @else
            <p>Use the account controls in Qarz-Qurs to request correction or account deletion.</p>
        @endif
    </section>
</main>
</body>
</html>
