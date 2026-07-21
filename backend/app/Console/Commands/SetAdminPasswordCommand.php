<?php

declare(strict_types=1);

namespace App\Console\Commands;

use App\Domain\Users\Models\User;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\Hash;

final class SetAdminPasswordCommand extends Command
{
    protected $signature = 'admin:password
        {phone : User phone number}
        {password? : New admin password. If omitted, the command prompts securely.}';

    protected $description = 'Set the password used for admin dashboard login.';

    public function handle(): int
    {
        $user = User::query()
            ->where('phone', (string) $this->argument('phone'))
            ->first();

        if (! $user instanceof User) {
            $this->error('User not found.');

            return self::FAILURE;
        }

        $password = $this->argument('password');
        if (! is_string($password) || $password === '') {
            $password = (string) $this->secret('New admin password');
        }

        if (mb_strlen($password) < 16) {
            $this->error('Password must be at least 16 characters.');

            return self::FAILURE;
        }

        if (! preg_match('/[a-z]/', $password)) {
            $this->error('Password must contain at least one lowercase letter.');

            return self::FAILURE;
        }

        if (! preg_match('/[A-Z]/', $password)) {
            $this->error('Password must contain at least one uppercase letter.');

            return self::FAILURE;
        }

        if (! preg_match('/\d/', $password)) {
            $this->error('Password must contain at least one number.');

            return self::FAILURE;
        }

        if (! preg_match('/[^A-Za-z0-9]/', $password)) {
            $this->error('Password must contain at least one symbol.');

            return self::FAILURE;
        }

        $user->forceFill([
            'password' => Hash::make($password),
        ])->save();

        activity('admin')
            ->performedOn($user)
            ->event('admin_password_set')
            ->withProperties([
                'source' => 'artisan',
            ])
            ->log('admin.password.set');

        $this->info("Admin password set for {$user->phone}.");

        return self::SUCCESS;
    }
}
