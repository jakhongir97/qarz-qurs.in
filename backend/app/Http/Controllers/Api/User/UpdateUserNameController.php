<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\User;

use App\Domain\Users\Actions\UpdateUserNameAction;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

final class UpdateUserNameController extends Controller
{
    public function __invoke(Request $request, UpdateUserNameAction $action): JsonResponse
    {
        // Many users go by a single name; `last_name` is nullable in the users
        // table, so requiring it here only locked those users out of correcting
        // their first name.
        $validated = $request->validate([
            'first_name' => ['required', 'string', 'max:100'],
            'last_name'  => ['nullable', 'string', 'max:100'],
        ]);

        $user = $action->execute(
            userId: (int) $request->user()->id,
            firstName: $validated['first_name'],
            lastName: $validated['last_name'] ?? '',
        );

        return response()->json([
            'data' => [
                'id' => $user->id,
                'phone' => $user->phone,
                'first_name' => $user->first_name,
                'last_name' => $user->last_name,
                'role' => $user->role,
                'status' => $user->status->value,
            ],
        ]);
    }
}
