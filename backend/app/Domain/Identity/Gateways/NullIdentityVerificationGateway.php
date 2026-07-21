<?php

declare(strict_types=1);

namespace App\Domain\Identity\Gateways;

use App\Domain\Identity\Contracts\IdentityVerificationGateway;
use App\Domain\Shared\Exceptions\DomainException;

final class NullIdentityVerificationGateway implements IdentityVerificationGateway
{
    /**
     * @return array<string,mixed>
     */
    public function createSession(array $payload = [], ?string $correlationId = null): array
    {
        throw new DomainException(
            message: 'Identity verification is disabled.',
            status: 503,
            codeKey: 'identity.disabled'
        );
    }

    /**
     * @return array<string,mixed>
     */
    public function getData(string $code, ?string $correlationId = null): array
    {
        throw new DomainException(
            message: 'Identity verification is disabled.',
            status: 503,
            codeKey: 'identity.disabled'
        );
    }
}
