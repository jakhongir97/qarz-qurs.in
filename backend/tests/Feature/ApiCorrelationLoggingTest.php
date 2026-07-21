<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Http\Middleware\CorrelateRequests;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Log;
use Mockery;
use Symfony\Component\HttpFoundation\JsonResponse;
use Symfony\Component\HttpKernel\Exception\NotFoundHttpException;
use Tests\TestCase;

final class ApiCorrelationLoggingTest extends TestCase
{
    public function test_it_never_logs_client_payloads_responses_or_device_identifiers(): void
    {
        Log::spy();

        $request = Request::create('/api/auth/myid/session', 'POST', [
            'phone_number' => '998901234567',
            'pass_data' => 'AD1234567',
            'birth_date' => '2000-02-01',
        ], server: [
            'CONTENT_TYPE' => 'application/json',
            'HTTP_X_DEVICE_ID' => 'private-device-id',
        ], content: json_encode([
            'phone_number' => '998901234567',
            'pass_data' => 'AD1234567',
            'birth_date' => '2000-02-01',
        ], JSON_THROW_ON_ERROR));

        (new CorrelateRequests)->handle(
            $request,
            static fn (): JsonResponse => new JsonResponse([
                'data' => [
                    'phone_number' => '998901234567',
                    'session_id' => 'private-session-id',
                ],
            ])
        );

        Log::shouldHaveReceived('info')->with('Client API request received.', Mockery::on(
            static fn (array $context): bool => ! array_key_exists('payload', $context)
                && ! array_key_exists('query', $context)
                && ! array_key_exists('ip_address', $context)
                && ! array_key_exists('device_id', $context['client'] ?? [])
        ));
        Log::shouldHaveReceived('info')->with('Client API response sent.', Mockery::on(
            static fn (array $context): bool => ! array_key_exists('body', $context)
        ));
    }

    public function test_it_logs_api_response_when_route_is_not_found(): void
    {
        Log::spy();

        $request = Request::create('/api/contact', 'GET', server: [
            'HTTP_ACCEPT' => 'application/json',
            'HTTP_X_CORRELATION_ID' => 'corr_585704e9-1910-48fb-afc4-6696547f3bf5',
            'HTTP_USER_AGENT' => 'Symfony',
        ]);

        $response = (new CorrelateRequests)->handle(
            $request,
            static fn (): never => throw new NotFoundHttpException('The route api/contact could not be found.')
        );

        self::assertSame(404, $response->getStatusCode());
        self::assertSame('corr_585704e9-1910-48fb-afc4-6696547f3bf5', $response->headers->get('X-Correlation-ID'));

        Log::shouldHaveReceived('info')->with('Client API request received.', Mockery::on(
            static fn (array $context): bool => ($context['correlation_id'] ?? null) === 'corr_585704e9-1910-48fb-afc4-6696547f3bf5'
                && ($context['step'] ?? null) === 'client_api_request'
                && ($context['surface'] ?? null) === 'client_api'
                && ($context['method'] ?? null) === 'GET'
                && ($context['path'] ?? null) === '/api/contact'
                && array_key_exists('route', $context)
                && $context['route'] === null
        ));

        Log::shouldHaveReceived('info')->with('Client API response sent.', Mockery::on(
            static fn (array $context): bool => ($context['correlation_id'] ?? null) === 'corr_585704e9-1910-48fb-afc4-6696547f3bf5'
                && ($context['step'] ?? null) === 'client_api_response'
                && ($context['surface'] ?? null) === 'client_api'
                && ($context['method'] ?? null) === 'GET'
                && ($context['path'] ?? null) === '/api/contact'
                && array_key_exists('route', $context)
                && $context['route'] === null
                && ($context['status'] ?? null) === 404
                && ($context['successful'] ?? null) === false
                && ($context['headers']['x-correlation-id'] ?? null) === 'corr_585704e9-1910-48fb-afc4-6696547f3bf5'
        ));
    }

    public function test_it_redacts_myid_completion_capability_from_request_and_response_paths(): void
    {
        Log::spy();
        $capability = str_repeat('a', 64);
        $request = Request::create('/api/auth/myid/verifications/'.$capability.'/complete', 'POST', [
            'code' => 'private-provider-code',
        ]);

        (new CorrelateRequests)->handle(
            $request,
            static fn (): JsonResponse => new JsonResponse(['ok' => true]),
        );

        foreach (['Client API request received.', 'Client API response sent.'] as $message) {
            Log::shouldHaveReceived('info')->with($message, Mockery::on(
                static fn (array $context): bool => ($context['path'] ?? null)
                    === '/api/auth/myid/verifications/[redacted]/complete'
            ));
        }
    }

    public function test_it_labels_admin_dashboard_api_requests_separately(): void
    {
        Log::spy();

        $request = Request::create('/admin/api/feature-flags', 'GET', server: [
            'HTTP_ACCEPT' => 'application/json',
            'HTTP_X_CORRELATION_ID' => 'corr_admin_dashboard_api',
            'HTTP_USER_AGENT' => 'Chrome',
        ]);

        $response = (new CorrelateRequests)->handle(
            $request,
            static fn (): JsonResponse => new JsonResponse([
                'data' => [
                    ['key' => 'obligations.legalization.pair_required', 'enabled' => false],
                ],
            ])
        );

        self::assertSame(200, $response->getStatusCode());
        self::assertSame('corr_admin_dashboard_api', $response->headers->get('X-Correlation-ID'));

        Log::shouldHaveReceived('info')->with('Admin dashboard API request received.', Mockery::on(
            static fn (array $context): bool => ($context['correlation_id'] ?? null) === 'corr_admin_dashboard_api'
                && ($context['step'] ?? null) === 'admin_dashboard_api_request'
                && ($context['surface'] ?? null) === 'admin_dashboard_api'
                && ($context['method'] ?? null) === 'GET'
                && ($context['path'] ?? null) === '/admin/api/feature-flags'
                && ! array_key_exists('payload', $context)
                && ($context['client']['user_agent'] ?? null) === 'Chrome'
        ));

        Log::shouldHaveReceived('info')->with('Admin dashboard API response sent.', Mockery::on(
            static fn (array $context): bool => ($context['correlation_id'] ?? null) === 'corr_admin_dashboard_api'
                && ($context['step'] ?? null) === 'admin_dashboard_api_response'
                && ($context['surface'] ?? null) === 'admin_dashboard_api'
                && ($context['method'] ?? null) === 'GET'
                && ($context['path'] ?? null) === '/admin/api/feature-flags'
                && ($context['status'] ?? null) === 200
                && ! array_key_exists('body', $context)
        ));
    }
}
