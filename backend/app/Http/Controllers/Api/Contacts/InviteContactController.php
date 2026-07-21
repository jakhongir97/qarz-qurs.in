<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Contacts;

use App\Domain\Contacts\Actions\InviteContactAction;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

final class InviteContactController extends Controller
{
    public function __invoke(Request $request, InviteContactAction $action): JsonResponse
    {
        $validated = $request->validate([
            'phone' => ['required', 'string', 'max:32'],
        ]);

        $inviteLink = $action->execute(
            inviterId: (int) $request->user()->id,
            phone: $validated['phone'],
        );

        return response()->json([
            'invite_link' => $inviteLink,
        ]);
    }
}
