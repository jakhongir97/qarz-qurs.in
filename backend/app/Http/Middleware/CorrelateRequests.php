<?php

declare(strict_types=1);

namespace App\Http\Middleware;

use App\Domain\Shared\Support\CorrelationId;
use Closure;
use Illuminate\Contracts\Debug\ExceptionHandler;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Log;
use Symfony\Component\HttpFoundation\Response;
use Throwable;

final class CorrelateRequests
{
    /**
     * @param  Closure(Request): Response  $next
     */
    public function handle(Request $request, Closure $next): Response
    {
        $correlationId = CorrelationId::fromRequest($request);
        $request->attributes->set('correlation_id', $correlationId);

        Log::shareContext([
            'correlation_id' => $correlationId,
        ]);

        $apiSurface = $this->apiSurface($request);
        $startedAt = microtime(true);

        if ($apiSurface !== null) {
            $this->logIncomingRequest($request, $apiSurface);
        }

        try {
            $response = $next($request);
        } catch (Throwable $exception) {
            $response = $this->renderExceptionResponse($request, $exception);
        }

        $correlationId = CorrelationId::fromRequest($request);
        $response->headers->set('X-Correlation-ID', $correlationId);

        if ($apiSurface !== null) {
            $this->logOutgoingResponse($request, $response, $startedAt, $apiSurface);
        }

        return $response;
    }

    private function renderExceptionResponse(Request $request, Throwable $exception): Response
    {
        $handler = app(ExceptionHandler::class);
        $handler->report($exception);

        return $handler->render($request, $exception);
    }

    private function logIncomingRequest(Request $request, string $apiSurface): void
    {
        $context = [
            'correlation_id' => CorrelationId::fromRequest($request),
            'step' => $apiSurface.'_request',
            'surface' => $apiSurface,
            'method' => $request->method(),
            'path' => $this->safePath($request),
            'route' => $request->route()?->getName(),
            'client' => $this->clientMetadata($request),
        ];

        Log::info($this->requestLogMessage($apiSurface), $context);
    }

    private function logOutgoingResponse(Request $request, Response $response, float $startedAt, string $apiSurface): void
    {
        $headers = $this->responseHeaders($response);
        $context = [
            'correlation_id' => CorrelationId::fromRequest($request),
            'step' => $apiSurface.'_response',
            'surface' => $apiSurface,
            'method' => $request->method(),
            'path' => $this->safePath($request),
            'route' => $request->route()?->getName(),
            'status' => $response->getStatusCode(),
            'successful' => $response->getStatusCode() >= 200 && $response->getStatusCode() < 400,
            'duration_ms' => (int) round((microtime(true) - $startedAt) * 1000),
        ];

        if ($headers !== []) {
            $context['headers'] = $headers;
        }

        Log::info($this->responseLogMessage($apiSurface), $context);
    }

    private function apiSurface(Request $request): ?string
    {
        if ($request->is('admin/api/*')) {
            return 'admin_dashboard_api';
        }

        if ($request->is('api/*')) {
            return 'client_api';
        }

        return null;
    }

    private function requestLogMessage(string $apiSurface): string
    {
        return $apiSurface === 'admin_dashboard_api'
            ? 'Admin dashboard API request received.'
            : 'Client API request received.';
    }

    private function responseLogMessage(string $apiSurface): string
    {
        return $apiSurface === 'admin_dashboard_api'
            ? 'Admin dashboard API response sent.'
            : 'Client API response sent.';
    }

    /**
     * @return array<string,string>
     */
    private function clientMetadata(Request $request): array
    {
        return array_filter([
            'app_version' => $this->firstNonEmpty(
                $request->headers->get('X-App-Version'),
                $request->input('app_version')
            ),
            'app_build' => $request->headers->get('X-App-Build'),
            'platform' => $this->firstNonEmpty(
                $request->headers->get('X-Platform'),
                $request->input('platform')
            ),
            'os_version' => $request->headers->get('X-OS-Version'),
            'locale' => $this->firstNonEmpty(
                $request->headers->get('X-Locale'),
                $request->input('locale'),
                $request->headers->get('Accept-Language')
            ),
            'content_type' => $request->headers->get('Content-Type'),
            'user_agent' => $request->headers->get('User-Agent'),
        ], static fn (mixed $value): bool => is_string($value) && trim($value) !== '');
    }

    private function firstNonEmpty(mixed ...$values): ?string
    {
        foreach ($values as $value) {
            if (is_string($value) && trim($value) !== '') {
                return $value;
            }
        }

        return null;
    }

    private function safePath(Request $request): string
    {
        $path = '/'.ltrim($request->path(), '/');

        return (string) preg_replace(
            '#^/api/auth/myid/verifications/[^/]+/complete/?$#i',
            '/api/auth/myid/verifications/[redacted]/complete',
            $path,
        );
    }

    /**
     * @return array<string,mixed>
     */
    private function responseHeaders(Response $response): array
    {
        $headers = [];

        foreach ($response->headers->all() as $key => $values) {
            $headers[$key] = $this->shouldRedact($key)
                ? '[redacted]'
                : (count($values) === 1 ? $values[0] : $values);
        }

        return $headers;
    }

    private function shouldRedact(string $key): bool
    {
        $key = strtolower($key);

        return $key === 'authorization'
            || $key === 'code'
            || $key === 'cookie'
            || $key === 'set-cookie'
            || str_contains($key, 'password')
            || str_contains($key, 'secret')
            || str_contains($key, 'hash')
            || str_contains($key, 'token')
            || str_contains($key, 'otp');
    }
}
