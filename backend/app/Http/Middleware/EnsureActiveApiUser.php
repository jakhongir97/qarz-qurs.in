<?php

declare(strict_types=1);

namespace App\Http\Middleware;

use App\Domain\Users\Enums\UserStatusEnum;
use Closure;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

final class EnsureActiveApiUser
{
    /**
     * @param  Closure(Request): Response  $next
     */
    public function handle(Request $request, Closure $next): Response
    {
        $user = $request->user();

        if ($user === null || $user->status !== UserStatusEnum::ACTIVE) {
            $user?->tokens()->delete();

            return new JsonResponse([
                'message' => 'Unauthenticated.',
                'code' => 'auth.user_inactive',
            ], 401);
        }

        return $next($request);
    }
}
