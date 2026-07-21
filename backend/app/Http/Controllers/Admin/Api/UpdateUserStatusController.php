<?php

declare(strict_types=1);

namespace App\Http\Controllers\Admin\Api;

use App\Domain\Users\Enums\UserStatusEnum;
use App\Domain\Users\Models\User;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Illuminate\Validation\Rule;

final class UpdateUserStatusController extends Controller
{
    public function __invoke(Request $request, User $user): JsonResponse
    {
        $validated = $request->validate([
            'status' => [
                'required',
                'integer',
                Rule::in([
                    UserStatusEnum::ACTIVE->value,
                    UserStatusEnum::BLOCKED->value,
                    UserStatusEnum::SUSPENDED->value,
                ]),
            ],
            'reason' => ['nullable', 'string', 'max:1000'],
        ]);

        if ($user->hasRole('super_admin') && ! $request->user()->hasRole('super_admin')) {
            abort(403, 'Only a super admin can change another super admin.');
        }

        $oldStatus = $user->status;
        $newStatus = UserStatusEnum::from((int) $validated['status']);

        DB::transaction(static function () use ($user, $newStatus): void {
            $user->forceFill(['status' => $newStatus]);

            if ($newStatus !== UserStatusEnum::ACTIVE) {
                $user->setRememberToken(Str::random(60));
            }

            $user->save();

            if ($newStatus !== UserStatusEnum::ACTIVE) {
                $user->tokens()->delete();

                if (config('session.driver') === 'database') {
                    $sessionTable = (string) config('session.table', 'sessions');
                    $sessionConnection = DB::connection(config('session.connection'));
                    if ($sessionConnection->getSchemaBuilder()->hasTable($sessionTable)) {
                        $sessionConnection
                            ->table($sessionTable)
                            ->where('user_id', (int) $user->id)
                            ->delete();
                    }
                }
            }
        });

        activity('admin')
            ->causedBy($request->user())
            ->performedOn($user)
            ->event('user_status_updated')
            ->withProperties([
                'old_status' => $oldStatus->value,
                'new_status' => $newStatus->value,
                'reason' => $validated['reason'] ?? null,
                'ip' => $request->ip(),
            ])
            ->log('admin.user.status_updated');

        return response()->json([
            'data' => [
                'id' => $user->id,
                'status' => [
                    'value' => $user->status->value,
                    'label' => $user->status->label(),
                ],
            ],
        ]);
    }
}
