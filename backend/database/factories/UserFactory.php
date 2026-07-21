<?php

namespace Database\Factories;

use App\Domain\Identity\Enums\UserIdentificationStatusEnum;
use App\Domain\Users\Enums\UserStatusEnum;
use App\Domain\Users\Models\User;
use Illuminate\Database\Eloquent\Factories\Factory;

/**
 * @extends Factory<User>
 */
class UserFactory extends Factory
{
    protected $model = User::class;

    /**
     * Define the model's default state.
     *
     * @return array<string, mixed>
     */
    public function definition(): array
    {
        return [
            'first_name' => $this->faker->firstName(),
            'last_name' => $this->faker->lastName(),
            'phone' => '99890' . $this->faker->unique()->numerify('######'),
            'status' => UserStatusEnum::ACTIVE,
            'identification_status' => UserIdentificationStatusEnum::UNVERIFIED,
        ];
    }
}
