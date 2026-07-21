<?php

declare(strict_types=1);

namespace App\Domain\Auth\Actions;

use App\Domain\Auth\Models\PhoneOtpChallenge;
use App\Domain\Auth\Support\PhoneNormalizer;
use App\Domain\Shared\Exceptions\DomainException;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Http;
use Throwable;

final readonly class RequestPhoneOtpAction
{
    public function execute(string $phone): PhoneOtpChallenge
    {
        $normalizedPhone = PhoneNormalizer::normalize($phone);

        if ($normalizedPhone === null) {
            throw new DomainException(
                message: 'Phone number is invalid.',
                status: 422,
                codeKey: 'auth.phone_invalid'
            );
        }

        $result = DB::transaction(function () use ($normalizedPhone): array {
            /** @var PhoneOtpChallenge|null $latestChallenge */
            $latestChallenge = PhoneOtpChallenge::query()
                ->where('phone', $normalizedPhone)
                ->whereNull('verified_at')
                ->latest('id')
                ->lockForUpdate()
                ->first();

            $cooldownSeconds = max(1, (int) config('auth_otp.resend_cooldown_seconds', 60));

            if ($latestChallenge?->created_at?->isAfter(now()->subSeconds($cooldownSeconds))) {
                throw new DomainException(
                    message: 'Please wait before requesting another OTP code.',
                    status: 429,
                    codeKey: 'auth.otp_cooldown'
                );
            }

            if ($latestChallenge && $latestChallenge->expires_at->isFuture()) {
                $latestChallenge->forceFill(['expires_at' => now()])->save();
            }

            [$otpCode, $requiresDelivery] = $this->otpCode($normalizedPhone);

            /** @var PhoneOtpChallenge $challenge */
            $challenge = PhoneOtpChallenge::query()->create([
                'phone' => $normalizedPhone,
                'otp_hash' => Hash::make($otpCode),
                'expires_at' => now()->addMinutes(max(1, (int) config('auth_otp.expires_minutes', 10))),
            ]);

            return [$challenge, $otpCode, $requiresDelivery];
        });

        /** @var PhoneOtpChallenge $challenge */
        [$challenge, $otpCode, $requiresDelivery] = $result;
        if ($requiresDelivery) {
            $this->deliver($normalizedPhone, $otpCode, $challenge);
        }

        return $challenge;
    }

    /**
     * @return array{0:string,1:bool}
     */
    private function otpCode(string $normalizedPhone): array
    {
        $fixedCode = config('auth_otp.fixed_code');
        $allowedPhones = array_filter(array_map(
            [PhoneNormalizer::class, 'normalize'],
            (array) config('auth_otp.fixed_code_phones', [])
        ));

        if (! app()->environment('production')
            && is_string($fixedCode)
            && preg_match('/^\d{6}$/', $fixedCode) === 1
            && in_array($normalizedPhone, $allowedPhones, true)) {
            return [$fixedCode, false];
        }

        return [str_pad((string) random_int(0, 999999), 6, '0', STR_PAD_LEFT), true];
    }

    private function deliver(string $phone, string $code, PhoneOtpChallenge $challenge): void
    {
        $url = trim((string) config('auth_otp.delivery.url'));
        $scheme = strtolower((string) parse_url($url, PHP_URL_SCHEME));
        if ($url === '' || (app()->environment('production') && $scheme !== 'https')) {
            $this->failDelivery($challenge);
        }

        try {
            $request = Http::acceptJson()
                ->asJson()
                ->timeout(max(1, (int) config('auth_otp.delivery.timeout_seconds', 10)));
            $token = trim((string) config('auth_otp.delivery.token'));
            if ($token !== '') {
                $request = $request->withToken($token);
            }

            $response = $request->post($url, [
                'phone' => $phone,
                'code' => $code,
                'sender' => trim((string) config('auth_otp.delivery.sender', 'Qarz-Qurs')),
                'purpose' => 'authentication',
            ]);
        } catch (Throwable) {
            $this->failDelivery($challenge);
        }

        if (! $response->successful()) {
            $this->failDelivery($challenge);
        }
    }

    private function failDelivery(PhoneOtpChallenge $challenge): never
    {
        $challenge->forceFill(['expires_at' => now()])->save();

        throw new DomainException(
            message: 'Unable to send the OTP code. Please try again later.',
            status: 503,
            codeKey: 'auth.otp_delivery_failed'
        );
    }
}
