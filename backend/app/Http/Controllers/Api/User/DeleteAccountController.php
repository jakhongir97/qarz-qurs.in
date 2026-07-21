<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\User;

use App\Domain\Users\Actions\DeleteAccountAction;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Throwable;

final class DeleteAccountController
{
    /**
     * @param Request $request
     * @param DeleteAccountAction $service
     * @return Response
     * @throws Throwable
     */
    public function __invoke(Request $request, DeleteAccountAction $service): Response
    {
        $user = $request->user();

        if ($user === null) {
            abort(401);
        }

        $service->execute($user);

        return response()->noContent();
    }
}
