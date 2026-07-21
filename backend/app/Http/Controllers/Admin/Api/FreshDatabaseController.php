<?php

declare(strict_types=1);

namespace App\Http\Controllers\Admin\Api;

use App\Domain\Users\Models\User;
use App\Http\Controllers\Controller;
use Database\Seeders\AdminRoleSeeder;
use Illuminate\Contracts\Console\Kernel as ConsoleKernel;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Log;
use Illuminate\Validation\Rule;
use Spatie\Permission\PermissionRegistrar;
use Symfony\Component\HttpKernel\Exception\HttpException;

final class FreshDatabaseController extends Controller
{
    public function __invoke(Request $request, ConsoleKernel $artisan): JsonResponse
    {
        abort_unless(
            app()->environment((array) config('admin.database_refresh.allowed_environments', [])),
            404
        );

        $confirmation = (string) config('admin.database_refresh.confirmation', 'FRESH DATABASE');

        $request->validate([
            'confirmation' => ['required', 'string', Rule::in([$confirmation])],
        ]);

        $adminSnapshots = $this->superAdminSnapshots($request);
        $requestingAdmin = $this->requestingAdminSnapshot($request, $adminSnapshots);

        Log::warning('Admin requested a database refresh.', [
            'admin_id' => $request->user()?->getKey(),
            'admin_phone' => $requestingAdmin['phone'],
            'environment' => app()->environment(),
        ]);

        $exitCode = $artisan->call('migrate:fresh', [
            '--force' => true,
        ]);

        if ($exitCode !== 0) {
            throw new HttpException(500, __('admin.js.database.failed'));
        }

        $exitCode = $artisan->call('db:seed', [
            '--class' => AdminRoleSeeder::class,
            '--force' => true,
        ]);

        if ($exitCode !== 0) {
            throw new HttpException(500, __('admin.js.database.failed'));
        }

        $this->restoreSuperAdminAccounts($adminSnapshots);

        return response()->json([
            'message' => __('admin.js.database.success'),
        ]);
    }

    /**
     * @return array<string,mixed>
     */
    /**
     * @return list<array<string,mixed>>
     */
    private function superAdminSnapshots(Request $request): array
    {
        $user = $request->user();

        if (! $user instanceof User || ! is_string($user->phone) || $user->phone === '') {
            throw new HttpException(500, __('admin.js.database.failed'));
        }

        $superAdmins = User::query()
            ->role('super_admin')
            ->get();

        if (! $superAdmins->contains(fn (User $admin): bool => $admin->is($user))) {
            $superAdmins->push($user);
        }

        return $superAdmins
            ->filter(static fn (User $admin): bool => is_string($admin->phone) && $admin->phone !== '')
            ->map(fn (User $admin): array => $this->userSnapshot($admin))
            ->values()
            ->all();
    }

    /**
     * @param  list<array<string,mixed>>  $snapshots
     * @return array<string,mixed>
     */
    private function requestingAdminSnapshot(Request $request, array $snapshots): array
    {
        $user = $request->user();

        if (! $user instanceof User || ! is_string($user->phone) || $user->phone === '') {
            throw new HttpException(500, __('admin.js.database.failed'));
        }

        foreach ($snapshots as $snapshot) {
            if (($snapshot['phone'] ?? null) === $user->phone) {
                return $snapshot;
            }
        }

        throw new HttpException(500, __('admin.js.database.failed'));
    }

    /**
     * @return array<string,mixed>
     */
    private function userSnapshot(User $user): array
    {
        return [
            'phone' => $user->phone,
            'password' => $user->getAuthPassword(),
            'first_name' => $user->first_name,
            'last_name' => $user->last_name,
            'middle_name' => $user->middle_name,
            'role' => $user->role,
            'status' => $user->getRawOriginal('status') ?: 1,
            'identification_status' => $user->getRawOriginal('identification_status') ?: 1,
            'identification_provider' => $user->identification_provider,
            'pinfl' => $user->pinfl,
            'date_of_birth' => $user->date_of_birth,
            'gender' => $user->gender,
            'identified_at' => $user->identified_at,
            'identity_profile' => $user->identity_profile,
        ];
    }

    /**
     * @param  array<string,mixed>  $snapshot
     */
    /**
     * @param  list<array<string,mixed>>  $snapshots
     */
    private function restoreSuperAdminAccounts(array $snapshots): void
    {
        app(PermissionRegistrar::class)->forgetCachedPermissions();

        foreach ($snapshots as $snapshot) {
            $this->restoreSuperAdminAccount($snapshot);
        }
    }

    /**
     * @param  array<string,mixed>  $snapshot
     */
    private function restoreSuperAdminAccount(array $snapshot): void
    {
        $user = User::withTrashed()->firstOrNew([
            'phone' => $snapshot['phone'],
        ]);

        $user->forceFill([
            'phone' => $snapshot['phone'],
            'password' => $snapshot['password'],
            'first_name' => $snapshot['first_name'],
            'last_name' => $snapshot['last_name'],
            'middle_name' => $snapshot['middle_name'],
            'role' => $snapshot['role'] ?: 'admin',
            'status' => $snapshot['status'],
            'identification_status' => $snapshot['identification_status'],
            'identification_provider' => $snapshot['identification_provider'],
            'pinfl' => $snapshot['pinfl'],
            'date_of_birth' => $snapshot['date_of_birth'],
            'gender' => $snapshot['gender'],
            'identified_at' => $snapshot['identified_at'],
            'identity_profile' => $snapshot['identity_profile'],
            'deleted_at' => null,
        ])->save();

        $user->syncRoles(['super_admin']);
    }
}
