<?php

declare(strict_types=1);

namespace App\Domain\Users\Exceptions;

use RuntimeException;

class UserHasPendingActionsException extends RuntimeException
{
    public function __construct()
    {
        parent::__construct('User has pending actions and cannot delete account.');
    }
}
