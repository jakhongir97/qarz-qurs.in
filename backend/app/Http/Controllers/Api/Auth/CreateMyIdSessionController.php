<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Auth;

use App\Domain\Auth\Actions\ResolveConfirmedPhoneAction;
use App\Domain\Identity\Actions\CreateMyIdVerificationSessionAction;
use App\Domain\Shared\Support\CorrelationId;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

final class CreateMyIdSessionController extends Controller
{
    public function __construct(
        private readonly CreateMyIdVerificationSessionAction $action,
        private readonly ResolveConfirmedPhoneAction $resolveConfirmedPhone,
    ) {}

    public function __invoke(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'accepted_legal_documents' => ['nullable', 'array'],
            'accepted_legal_documents.*.code' => ['nullable', 'string', 'max:64'],
            'accepted_legal_documents.*.version' => ['nullable', 'string', 'max:64'],
            'accepted_legal_documents.*.content_hash' => ['nullable', 'string', 'size:64'],
            'device_id' => ['nullable', 'string', 'max:191'],
            'app_version' => ['nullable', 'string', 'max:64'],
            'locale' => ['nullable', 'string', 'max:16'],
            'phone_number' => ['required', 'string', 'min:9', 'max:32'],
            'phone_confirmation_token' => ['required', 'string', 'size:64'],
            'birth_date' => ['required', 'date_format:Y-m-d'],
            'is_resident' => ['nullable', 'boolean'],
            'pinfl' => ['prohibited'],
            'pass_data' => ['required', 'string', 'regex:/^[A-Z]{2}[0-9]{7}$/'],
            'passport_series' => ['prohibited'],
            'passport_number' => ['prohibited'],
            'threshold' => ['nullable', 'numeric', 'between:0.6,0.99'],
        ]);

        $acceptedLegalDocuments = (array) ($validated['accepted_legal_documents'] ?? []);
        $confirmedPhone = $this->resolveConfirmedPhone->execute(
            (string) $validated['phone_number'],
            (string) $validated['phone_confirmation_token'],
        );
        $acceptanceMetadata = [
            'ip_address' => $request->ip(),
            'user_agent' => $request->userAgent(),
            'device_id' => $validated['device_id'] ?? null,
            'app_version' => $validated['app_version'] ?? null,
            'locale' => $validated['locale'] ?? null,
            'phone_otp_challenge_id' => $confirmedPhone->id,
        ];

        unset(
            $validated['accepted_legal_documents'],
            $validated['device_id'],
            $validated['app_version'],
            $validated['locale'],
            $validated['phone_confirmation_token'],
        );

        $validated['phone_number'] = (string) $confirmedPhone->phone;
        $validated['is_resident'] ??= true;

        $correlationId = CorrelationId::fromRequest($request);

        $verification = $this->action->execute(
            sessionPayload: $validated,
            acceptedLegalDocuments: $acceptedLegalDocuments,
            acceptanceMetadata: $acceptanceMetadata,
            correlationId: $correlationId,
            userId: (int) $confirmedPhone->user_id,
        );
        $sdkPayload = $verification->sdk_payload ?? [];
        $completionToken = (string) $verification->getAttribute('completion_token');

        if ($completionToken === '') {
            throw new \LogicException('MyID completion capability was not issued.');
        }

        return response()->json([
            'data' => [
                'correlation_id' => (string) ($sdkPayload['correlation_id'] ?? $correlationId),
                // Backward-compatible field name; the value is a one-time opaque capability, not a database ID.
                'verification_id' => $completionToken,
                'provider' => (string) $verification->provider,
                'status' => (int) $verification->status->value,
                'requested_at' => $verification->requested_at?->toIso8601String(),
                'legal' => [
                    'accepted_documents' => $verification->legalAcceptances
                        ->map(static fn ($acceptance): array => $acceptance->publicPayload())
                        ->values()
                        ->all(),
                ],
                'sdk' => [
                    'provider' => (string) $verification->provider,
                    'flow' => (string) ($sdkPayload['flow'] ?? 'mobile_sdk'),
                    'session_id' => (string) ($sdkPayload['session_id'] ?? $verification->provider_session_id),
                    'client_hash_id' => (string) ($sdkPayload['client_hash_id'] ?? ''),
                    'client_hash' => (string) ($sdkPayload['client_hash'] ?? ''),
                    'environment' => (string) ($sdkPayload['environment'] ?? ''),
                    'expires_in_seconds' => (int) ($sdkPayload['expires_in_seconds'] ?? 600),
                ],
            ],
        ], 201);
    }
}
