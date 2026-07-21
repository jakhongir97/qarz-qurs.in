<?php

namespace App\Domain\Users\Exceptions;

use RuntimeException;

class UserHasOpenBalanceException extends RuntimeException
{
    public function __construct()
    {
        parent::__construct('User has open balance and cannot delete account.');
    }
}
