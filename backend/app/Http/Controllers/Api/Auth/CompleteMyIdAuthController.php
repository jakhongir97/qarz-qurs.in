<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Auth;

use App\Domain\Identity\Actions\CompleteMyIdVerificationAction;
use App\Domain\Identity\Enums\UserIdentificationStatusEnum;
use App\Domain\Identity\Enums\UserIdentityVerificationStatusEnum;
use App\Domain\Identity\Models\UserIdentityVerification;
use App\Domain\Shared\Exceptions\DomainException;
use App\Domain\Shared\Support\CorrelationId;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Arr;
use Illuminate\Support\Facades\Log;

final class CompleteMyIdAuthController extends Controller
{
    public function __construct(
        private readonly CompleteMyIdVerificationAction $action,
    ) {}

    public function __invoke(Request $request, string $verification): JsonResponse
    {
        $validated = $request->validate([
            'code' => ['required', 'string', 'max:2048'],
        ]);

        $verification = $this->resolveVerification($verification);

        $correlationId = CorrelationId::fromRequest(
            $request,
            is_array($verification->sdk_payload) ? Arr::get($verification->sdk_payload, 'correlation_id') : null,
        );
        $request->attributes->set('correlation_id', $correlationId);
        Log::shareContext(['correlation_id' => $correlationId]);

        $verification = $this->action->execute(
            verification: $verification,
            code: (string) $validated['code'],
            correlationId: $correlationId,
        );
        $verification->loadMissing('legalAcceptances.legalDocumentVersion.document');

        if ($verification->status !== UserIdentityVerificationStatusEnum::SUCCEEDED || ! $verification->user) {
            return response()->json([
                'verification' => [
                    'provider' => (string) $verification->provider,
                    'status' => (int) $verification->status->value,
                    'result_code' => $verification->result_code,
                    'comparison_value' => $verification->comparison_value,
                    'completed_at' => $verification->completed_at?->toIso8601String(),
                    'failed_at' => $verification->failed_at?->toIso8601String(),
                    'consent_at' => $verification->consent_at?->toIso8601String(),
                    'legal' => [
                        'accepted_documents' => $verification->legalAcceptances
                            ->map(static fn ($acceptance): array => $acceptance->publicPayload())
                            ->values()
                            ->all(),
                    ],
                ],
            ]);
        }

        $user = $verification->user;
        $token = $user->createToken('api')->plainTextToken;

        return response()->json([
            'token' => $token,
            'user' => [
                'id' => (int) $user->id,
                'phone' => $user->phone,
                'role' => $user->role,
                'status' => $user->status->value,
                'identification_status' => $user->identification_status->value,
                'requires_identification' => $user->identification_status !== UserIdentificationStatusEnum::VERIFIED,
            ],
            'verification' => [
                'provider' => (string) $verification->provider,
                'status' => (int) $verification->status->value,
                'result_code' => $verification->result_code,
                'comparison_value' => $verification->comparison_value,
                'completed_at' => $verification->completed_at?->toIso8601String(),
                'consent_at' => $verification->consent_at?->toIso8601String(),
                'legal' => [
                    'accepted_documents' => $verification->legalAcceptances
                        ->map(static fn ($acceptance): array => $acceptance->publicPayload())
                        ->values()
                        ->all(),
                ],
            ],
        ]);
    }

    private function resolveVerification(string $completionToken): UserIdentityVerification
    {
        $completionToken = trim($completionToken);

        /** @var UserIdentityVerification|null $verification */
        $verification = strlen($completionToken) === 64 && ctype_xdigit($completionToken)
            ? UserIdentityVerification::query()
                ->where('completion_token_hash', hash('sha256', $completionToken))
                ->where('completion_token_expires_at', '>', now())
                ->first()
            : null;

        if (! $verification instanceof UserIdentityVerification) {
            throw new DomainException(
                message: 'Identity verification session was not found or has expired.',
                status: 404,
                codeKey: 'identity.verification.not_found'
            );
        }

        return $verification;
    }
}
