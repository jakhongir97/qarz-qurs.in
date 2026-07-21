<?php

namespace App\Providers;

use App\Domain\Auth\Support\PhoneNormalizer;
use App\Domain\Groups\Models\Group;
use App\Domain\Identity\Contracts\IdentityVerificationGateway;
use App\Domain\Identity\Gateways\MyIdGateway;
use App\Domain\Identity\Gateways\NullIdentityVerificationGateway;
use App\Domain\Notifications\Contracts\PushGateway;
use App\Domain\Notifications\Gateways\ApnsPushGateway;
use App\Domain\Notifications\Gateways\NullPushGateway;
use App\Http\Policies\GroupPolicy;
use Illuminate\Cache\RateLimiting\Limit;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Support\ServiceProvider;

class AppServiceProvider extends ServiceProvider
{
    /**
     * Register any application services.
     */
    public function register(): void
    {
        $this->app->singleton(PushGateway::class, function () {
            return match ((string) config('push.driver', 'null')) {
                'apns' => new ApnsPushGateway,
                default => new NullPushGateway,
            };
        });

        $this->app->singleton(IdentityVerificationGateway::class, function () {
            return match ((string) config('services.myid.driver', 'null')) {
                'myid' => new MyIdGateway,
                default => new NullIdentityVerificationGateway,
            };
        });
    }

    /**
     * Bootstrap any application services.
     */
    public function boot(): void
    {
        RateLimiter::for('authenticated-api', static function (Request $request): Limit {
            return Limit::perMinute(max(1, (int) config('api.authenticated_requests_per_minute', 120)))
                ->by('authenticated-api:'.($request->user()?->getAuthIdentifier() ?? $request->ip()))
                ->response(static fn (Request $request, array $headers) => response()->json([
                    'message' => 'Too many requests.',
                    'code' => 'request.rate_limited',
                ], 429, $headers));
        });

        RateLimiter::for('otp-request', static function (Request $request): array {
            $phone = PhoneNormalizer::normalize($request->input('phone'))
                ?? hash('sha256', (string) $request->input('phone'));

            $response = static fn (Request $request, array $headers) => response()->json([
                'message' => 'Too many OTP requests.',
                'code' => 'auth.otp_rate_limited',
            ], 429, $headers);

            return [
                Limit::perMinute(max(1, (int) config('auth_otp.rate_limits.request.ip_per_minute', 10)))
                    ->by('otp-request-ip:'.$request->ip())
                    ->response($response),
                Limit::perHour(max(1, (int) config('auth_otp.rate_limits.request.phone_per_hour', 6)))
                    ->by('otp-request-phone:'.$phone)
                    ->response($response),
            ];
        });

        RateLimiter::for('otp-verify', static function (Request $request): array {
            $phone = PhoneNormalizer::normalize($request->input('phone'))
                ?? hash('sha256', (string) $request->input('phone'));

            $response = static fn (Request $request, array $headers) => response()->json([
                'message' => 'Too many OTP verification attempts.',
                'code' => 'auth.otp_rate_limited',
            ], 429, $headers);

            return [
                Limit::perMinute(max(1, (int) config('auth_otp.rate_limits.verify.ip_per_minute', 30)))
                    ->by('otp-verify-ip:'.$request->ip())
                    ->response($response),
                Limit::perMinute(max(1, (int) config('auth_otp.rate_limits.verify.phone_per_minute', 10)))
                    ->by('otp-verify-phone:'.$phone)
                    ->response($response),
            ];
        });

        $myIdRateLimitResponse = static fn (Request $request, array $headers) => response()->json([
            'message' => 'Too many requests.',
            'code' => 'request.rate_limited',
        ], 429, $headers);

        RateLimiter::for('myid-session', static function (Request $request) use ($myIdRateLimitResponse): array {
            $phone = PhoneNormalizer::normalize($request->input('phone_number'))
                ?? (string) $request->input('phone_number');

            return [
                Limit::perMinute(max(1, (int) config('identity.rate_limits.session.ip_per_minute', 10)))
                    ->by('myid-session-ip:'.$request->ip())
                    ->response($myIdRateLimitResponse),
                Limit::perHour(max(1, (int) config('identity.rate_limits.session.phone_per_hour', 5)))
                    ->by('myid-session-phone:'.hash('sha256', $phone))
                    ->response($myIdRateLimitResponse),
            ];
        });

        RateLimiter::for('myid-complete', static function (Request $request) use ($myIdRateLimitResponse): array {
            $verification = $request->route('verification');
            $verificationId = is_object($verification)
                ? (string) ($verification->external_id ?? '')
                : (string) $verification;

            return [
                Limit::perMinute(max(1, (int) config('identity.rate_limits.complete.ip_per_minute', 20)))
                    ->by('myid-complete-ip:'.$request->ip())
                    ->response($myIdRateLimitResponse),
                Limit::perMinute(max(1, (int) config('identity.rate_limits.complete.verification_per_minute', 5)))
                    ->by('myid-complete-verification:'.hash('sha256', $verificationId))
                    ->response($myIdRateLimitResponse),
            ];
        });

        Gate::policy(Group::class, GroupPolicy::class);

        Gate::define('viewLogViewer', static fn (?object $user = null): bool => $user?->can('admin.logs.view') ?? false);
        Gate::define('downloadLogFile', static fn (?object $user = null, mixed $file = null): bool => false);
        Gate::define('downloadLogFolder', static fn (?object $user = null, mixed $folder = null): bool => false);
        Gate::define('deleteLogFile', static fn (?object $user = null, mixed $file = null): bool => false);
        Gate::define('deleteLogFolder', static fn (?object $user = null, mixed $folder = null): bool => false);
    }
}
