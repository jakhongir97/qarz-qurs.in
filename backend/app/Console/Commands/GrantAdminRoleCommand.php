<?php

declare(strict_types=1);

namespace App\Console\Commands;

use App\Domain\Users\Models\User;
use Database\Seeders\AdminRoleSeeder;
use Illuminate\Console\Command;

final class GrantAdminRoleCommand extends Command
{
    protected $signature = 'admin:grant
        {phone : User phone number}
        {role=super_admin : Admin role to assign}';

    protected $description = 'Sync admin roles and assign an admin role to an existing user by phone.';

    public function handle(): int
    {
        $role = (string) $this->argument('role');
        $roles = array_keys((array) config('admin.roles', []));

        if (! in_array($role, $roles, true)) {
            $this->error('Unknown admin role. Allowed: '.implode(', ', $roles));

            return self::FAILURE;
        }

        $this->callSilent('db:seed', [
            '--class' => AdminRoleSeeder::class,
            '--force' => true,
        ]);

        $user = User::query()
            ->where('phone', (string) $this->argument('phone'))
            ->first();

        if (! $user instanceof User) {
            $this->error('User not found.');

            return self::FAILURE;
        }

        $user->assignRole($role);

        activity('admin')
            ->performedOn($user)
            ->event('admin_role_granted')
            ->withProperties([
                'role' => $role,
                'source' => 'artisan',
            ])
            ->log('admin.role.granted');

        $this->info("Assigned {$role} to {$user->phone}.");

        return self::SUCCESS;
    }
}
