<?php

declare(strict_types=1);

namespace App\Domain\Users\Exceptions;

use App\Domain\Shared\Exceptions\DomainException;

final class UserOwnsActiveGroupException extends DomainException
{
    public function __construct()
    {
        parent::__construct('User owns one or more active groups and cannot delete account.');
    }

    public function status(): int
    {
        return 409;
    }

    public function codeKey(): string
    {
        return 'owns_active_group';
    }
}
