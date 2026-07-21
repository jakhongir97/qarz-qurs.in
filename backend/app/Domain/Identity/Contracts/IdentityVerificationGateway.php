<?php

declare(strict_types=1);

namespace App\Domain\Identity\Contracts;

interface IdentityVerificationGateway
{
    /**
     * @return array<string,mixed>
     */
    public function createSession(array $payload = [], ?string $correlationId = null): array;

    /**
     * @return array<string,mixed>
     */
    public function getData(string $code, ?string $correlationId = null): array;
}
