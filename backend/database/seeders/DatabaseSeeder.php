<?php

namespace Database\Seeders;

use App\Domain\Contacts\Models\ContactLink;
use App\Domain\Identity\Enums\UserIdentificationStatusEnum;
use App\Domain\Users\Models\User;
use Illuminate\Database\Console\Seeds\WithoutModelEvents;
use Illuminate\Database\Seeder;
use Illuminate\Support\Collection;

class DatabaseSeeder extends Seeder
{
    use WithoutModelEvents;

    /**
     * Seed the application's database.
     */
    public function run(): void
    {
        $demoIdentificationStatus = app()->environment('production')
            ? UserIdentificationStatusEnum::UNVERIFIED
            : UserIdentificationStatusEnum::VERIFIED;

        $users = [
            ['first_name' => 'Demo',       'last_name' => 'Borrower',     'phone' => '998909999999'],
            ['first_name' => 'Jamshiddin', 'last_name' => 'Ismailov',    'phone' => '998901371500'],
            ['first_name' => 'Azimjon',    'last_name' => 'Najmiddinov', 'phone' => '998970010509'],
            ['first_name' => 'Axadjon',    'last_name' => 'Nematov',     'phone' => '998973040777'],
            ['first_name' => 'Temur',      'last_name' => 'Ashurov',     'phone' => '998901000003'],
            ['first_name' => 'Abdulaziz',  'last_name' => 'Abduqahhorov', 'phone' => '998901000004'],
            ['first_name' => 'Temur',      'last_name' => 'Beknazaravo', 'phone' => '998901000005'],
            ['first_name' => 'Temur',      'last_name' => 'Yusupov',     'phone' => '998901000006'],
            ['first_name' => 'Amirsaid',   'last_name' => 'Arifkhanov',  'phone' => '998901000007'],
            ['first_name' => 'Jamshid',    'last_name' => 'Maxkamov',    'phone' => '998901000008'],
        ];

        foreach ($users as $index => $data) {
            User::query()->create([
                'first_name' => $data['first_name'],
                'last_name' => $data['last_name'],
                'phone' => $data['phone'],
                'identification_status' => $demoIdentificationStatus,
            ]);
        }

        $testUser = User::query()->create([
            'first_name' => 'Test',
            'last_name' => 'User',
            'phone' => '998901234567',
            'identification_status' => $demoIdentificationStatus,
        ]);

        /** @var Collection<int, User> $otherUsers */
        $otherUsers = User::query()
            ->where('id', '!=', $testUser->id)
            ->get();

        foreach ($otherUsers as $user) {
            ContactLink::query()->create([
                'owner_id' => $testUser->id,
                'contact_user_id' => $user->id,
            ]);
        }

        $contactOwners = User::query()
            ->whereIn('phone', ['998909999999', '998901371500'])
            ->get();

        foreach ($contactOwners as $owner) {
            /** @var Collection<int, User> $contacts */
            $contacts = User::query()
                ->where('id', '!=', $owner->id)
                ->orderBy('id')
                ->limit(6)
                ->get();

            foreach ($contacts as $user) {
                ContactLink::query()->firstOrCreate([
                    'owner_id' => $owner->id,
                    'contact_user_id' => $user->id,
                ]);
            }
        }

        $this->call([
            AdminRoleSeeder::class,
            GroupSeeder::class,
            //            DebtSeeder::class,
            //            ExpenseSeeder::class,
            //            ExpenseBundleSeeder::class,
        ]);
    }
}
