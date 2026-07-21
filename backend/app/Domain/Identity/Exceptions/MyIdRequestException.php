<?php

declare(strict_types=1);

namespace App\Domain\Identity\Exceptions;

use App\Domain\Shared\Exceptions\DomainException;

final class MyIdRequestException extends DomainException
{
    /**
     * @param  array<string,mixed>  $responsePayload
     */
    public function __construct(
        string $message,
        int $status,
        ?string $codeKey,
        private readonly string $endpoint,
        private readonly int $httpStatus,
        private readonly array $responsePayload,
        private readonly ?string $correlationId = null,
    ) {
        parent::__construct($message, $status, $codeKey);
    }

    public function endpoint(): string
    {
        return $this->endpoint;
    }

    public function httpStatus(): int
    {
        return $this->httpStatus;
    }

    /**
     * @return array<string,mixed>
     */
    public function responsePayload(): array
    {
        return $this->responsePayload;
    }

    public function correlationId(): ?string
    {
        return $this->correlationId;
    }
}
