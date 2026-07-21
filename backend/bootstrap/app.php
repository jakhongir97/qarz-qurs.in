<?php

use App\Domain\Shared\Exceptions\DomainException;
use App\Http\Middleware\CorrelateRequests;
use App\Http\Middleware\EnsureActiveApiUser;
use App\Http\Middleware\EnsureActiveGroup;
use App\Http\Middleware\HandleInertiaRequests;
use Illuminate\Auth\Access\AuthorizationException;
use Illuminate\Auth\AuthenticationException;
use Illuminate\Database\Eloquent\ModelNotFoundException;
use Illuminate\Foundation\Application;
use Illuminate\Foundation\Bootstrap\LoadConfiguration;
use Illuminate\Foundation\Configuration\Exceptions;
use Illuminate\Foundation\Configuration\Middleware;
use Illuminate\Http\Request;
use Illuminate\Validation\ValidationException;
use Symfony\Component\HttpKernel\Exception\HttpExceptionInterface;

return Application::configure(basePath: dirname(__DIR__))
    ->withRouting(
        web: __DIR__.'/../routes/web.php',
        api: __DIR__.'/../routes/api.php',
        commands: __DIR__.'/../routes/console.php',
        health: '/up',
    )
    ->withBroadcasting(
        __DIR__.'/../routes/channels.php',
        ['prefix' => 'api', 'middleware' => ['api', 'auth:sanctum']]
    )
    ->withMiddleware(function (Middleware $middleware): void {
        $middleware->prepend(CorrelateRequests::class);

        app()->afterBootstrapping(LoadConfiguration::class, static function () use ($middleware): void {
            $trustedProxySetting = config('trustedproxy.proxies', []);
            if ($trustedProxySetting === [] || $trustedProxySetting === '') {
                return;
            }

            if (! is_string($trustedProxySetting)) {
                throw new RuntimeException('TRUSTED_PROXIES must be empty, *, or a comma-separated IP/CIDR list.');
            }

            if ($trustedProxySetting === '*') {
                $middleware->trustProxies(at: '*');

                return;
            }

            $trustedProxies = array_values(array_filter(array_map(
                'trim',
                explode(',', $trustedProxySetting),
            )));

            if ($trustedProxies === []) {
                throw new RuntimeException('TRUSTED_PROXIES must contain at least one IP address or CIDR.');
            }

            foreach ($trustedProxies as $trustedProxy) {
                [$address, $prefix] = array_pad(explode('/', $trustedProxy, 2), 2, null);
                $maxPrefix = filter_var($address, FILTER_VALIDATE_IP, FILTER_FLAG_IPV4) !== false
                    ? 32
                    : (filter_var($address, FILTER_VALIDATE_IP, FILTER_FLAG_IPV6) !== false ? 128 : null);

                if ($maxPrefix === null
                    || ($prefix !== null && (! ctype_digit($prefix) || (int) $prefix > $maxPrefix))) {
                    throw new RuntimeException('TRUSTED_PROXIES contains an invalid IP address or CIDR.');
                }
            }

            $middleware->trustProxies(at: $trustedProxies);
        });

        $middleware->web(append: [
            HandleInertiaRequests::class,
        ]);

        $middleware->alias([
            'group.active' => EnsureActiveGroup::class,
            'user.active' => EnsureActiveApiUser::class,
        ]);
    })
    ->withExceptions(function (Exceptions $exceptions): void {
        $isApiRequest = static function (Request $request): bool {
            return $request->expectsJson() || $request->is('api/*');
        };

        // Validation errors
        $exceptions->render(function (ValidationException $e, Request $request) use ($isApiRequest) {
            if (! $isApiRequest($request)) {
                return null;
            }

            return response()->json([
                'message' => 'Validation error.',
                'errors' => $e->errors(),
            ], 422);
        });

        // Unauthenticated (auth:sanctum, etc.)
        $exceptions->render(function (AuthenticationException $e, Request $request) use ($isApiRequest) {
            if (! $isApiRequest($request)) {
                return null;
            }

            return response()->json([
                'message' => 'Unauthenticated.',
            ], 401);
        });

        // Authorization / policies
        $exceptions->render(function (AuthorizationException $e, Request $request) use ($isApiRequest) {
            if (! $isApiRequest($request)) {
                return null;
            }

            return response()->json([
                'message' => 'This action is unauthorized.',
            ], 403);
        });

        // Model not found
        $exceptions->render(function (ModelNotFoundException $e, Request $request) use ($isApiRequest) {
            if (! $isApiRequest($request)) {
                return null;
            }

            return response()->json([
                'message' => 'Resource not found.',
            ], 404);
        });

        // Domain exceptions (business rules with status & code)
        $exceptions->render(function (DomainException $e, Request $request) use ($isApiRequest) {
            if (! $isApiRequest($request)) {
                return null;
            }

            return response()->json([
                'message' => $e->getMessage(),
                'code' => $e->codeKey(),
            ], $e->status());
        });

        // Domain / business rule violations
        $exceptions->render(function (InvalidArgumentException $e, Request $request) use ($isApiRequest) {
            if (! $isApiRequest($request)) {
                return null;
            }

            return response()->json([
                'message' => $e->getMessage() !== '' ? $e->getMessage() : 'Invalid request.',
            ], 422);
        });

        // HTTP exceptions
        $exceptions->render(function (HttpExceptionInterface $e, Request $request) use ($isApiRequest) {
            if (! $isApiRequest($request)) {
                return null;
            }

            return response()->json([
                'message' => $e->getMessage() !== '' ? $e->getMessage() : 'Request failed.',
            ], (int) $e->getStatusCode());
        });

        // Fallback (no stack traces)
        $exceptions->render(function (Throwable $e, Request $request) use ($isApiRequest) {
            if (! $isApiRequest($request)) {
                return null;
            }

            $debug = (bool) config('app.debug');

            return response()->json(
                $debug
                    ? [
                        'message' => $e->getMessage() !== '' ? $e->getMessage() : 'Server error.',
                        'exception' => get_class($e),
                        'file' => $e->getFile(),
                        'line' => $e->getLine(),
                        'trace' => collect($e->getTrace())->take(5),
                    ]
                    : [
                        'message' => 'Server error.',
                    ],
                500
            );
        });
    })->create();
