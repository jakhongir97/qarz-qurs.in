<?php

declare(strict_types=1);

namespace Database\Seeders;

use Illuminate\Database\Seeder;
use Spatie\Permission\Models\Permission;
use Spatie\Permission\Models\Role;
use Spatie\Permission\PermissionRegistrar;

final class AdminRoleSeeder extends Seeder
{
    public function run(): void
    {
        app(PermissionRegistrar::class)->forgetCachedPermissions();

        $permissions = collect((array) config('admin.roles', []))
            ->flatten()
            ->merge((array) config('admin.permissions', []))
            ->reject(fn (string $permission): bool => $permission === '*')
            ->unique()
            ->values();

        foreach ($permissions as $permission) {
            Permission::findOrCreate((string) $permission, 'web');
        }

        app(PermissionRegistrar::class)->forgetCachedPermissions();

        foreach ((array) config('admin.roles', []) as $roleName => $rolePermissions) {
            $role = Role::findOrCreate((string) $roleName, 'web');
            $role->syncPermissions(
                in_array('*', (array) $rolePermissions, true)
                    ? Permission::query()->pluck('name')->all()
                    : (array) $rolePermissions
            );
        }

        app(PermissionRegistrar::class)->forgetCachedPermissions();
    }
}
