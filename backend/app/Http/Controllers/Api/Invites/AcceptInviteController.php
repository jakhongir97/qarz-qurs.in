<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Invites;

use App\Domain\Contacts\Actions\AcceptInviteAction;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class AcceptInviteController extends Controller
{
    public function __invoke(Request $request, AcceptInviteAction $service): JsonResponse
    {
        $validated = $request->validate([
            'token' => ['required', 'string', 'max:2048'],
        ]);

        $user = $request->user();
        $result = $service->execute(
            tokenOrLink: (string) $validated['token'],
            acceptingUserId: (int) $user->getKey(),
            acceptingPhone: (string) $user->phone,
        );

        return response()->json([
            'status' => 'ok',
            'inviter_id' => $result['inviter_id'],
            'pair_id' => $result['pair_id'],
        ]);
    }
}
