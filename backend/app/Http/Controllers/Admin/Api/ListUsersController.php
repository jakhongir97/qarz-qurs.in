<?php

declare(strict_types=1);

namespace App\Http\Controllers\Admin\Api;

use App\Domain\Identity\Enums\UserIdentificationStatusEnum;
use App\Domain\Identity\Support\IdentityLookupHash;
use App\Domain\Users\Enums\UserStatusEnum;
use App\Domain\Users\Models\User;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

final class ListUsersController extends Controller
{
    public function __invoke(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'search' => ['nullable', 'string', 'max:100'],
            'status' => ['nullable', 'integer', Rule::enum(UserStatusEnum::class)],
            'identification_status' => ['nullable', 'integer', Rule::enum(UserIdentificationStatusEnum::class)],
            'per_page' => ['nullable', 'integer', 'min:1', 'max:100'],
        ]);

        $canViewSensitive = $request->user()->can('admin.users.view_sensitive');

        $users = User::query()
            ->with('roles:id,name')
            ->when(isset($validated['status']), fn ($query) => $query->where('status', (int) $validated['status']))
            ->when(isset($validated['identification_status']), fn ($query) => $query->where('identification_status', (int) $validated['identification_status']))
            ->when(isset($validated['search']), function ($query) use ($validated, $canViewSensitive): void {
                $search = trim((string) $validated['search']);
                $query->where(function ($query) use ($search, $canViewSensitive): void {
                    $query->where('phone', 'like', '%'.$search.'%')
                        ->orWhere('first_name', 'like', '%'.$search.'%')
                        ->orWhere('last_name', 'like', '%'.$search.'%');

                    if ($canViewSensitive) {
                        $query->orWhere('pinfl_hash', IdentityLookupHash::pinfl($search));
                    }

                    if (ctype_digit($search)) {
                        $query->orWhere('id', (int) $search);
                    }
                });
            })
            ->latest('id')
            ->paginate((int) ($validated['per_page'] ?? 25));

        $users->getCollection()->transform(fn (User $user): array => [
            'id' => $user->id,
            'full_name' => $user->full_name,
            'phone' => $user->phone,
            'status' => [
                'value' => $user->status->value,
                'label' => $user->status->label(),
            ],
            'identification_status' => [
                'value' => $user->identification_status->value,
                'label' => $user->identification_status->label(),
            ],
            'roles' => $user->roles->pluck('name')->values(),
            'created_at' => $user->created_at?->toIso8601String(),
        ]);

        return response()->json($users);
    }
}
