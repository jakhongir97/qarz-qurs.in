<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\User;

use App\Domain\Contacts\Models\ContactLink;
use App\Domain\Identity\Enums\UserIdentificationStatusEnum;
use App\Domain\Users\Enums\UserStatusEnum;
use App\Domain\Users\Models\User;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class UsersListController extends Controller
{
    public function __invoke(Request $request): JsonResponse
    {
        $actorId = (int) $request->user()->getKey();
        $users = User::query()
            ->whereIn(
                'id',
                ContactLink::query()
                    ->select('contact_user_id')
                    ->where('owner_id', $actorId)
            )
            ->whereIn(
                'id',
                ContactLink::query()
                    ->select('owner_id')
                    ->where('contact_user_id', $actorId)
            )
            ->where('status', UserStatusEnum::ACTIVE)
            ->where('identification_status', UserIdentificationStatusEnum::VERIFIED)
            ->select(['id', 'phone', 'first_name', 'last_name', 'role', 'status'])
            ->orderBy('id')
            ->get();

        return response()->json([
            'data' => $users,
            'total' => $users->count(),
        ]);
    }
}
