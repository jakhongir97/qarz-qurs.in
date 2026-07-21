<?php

declare(strict_types=1);

namespace App\Domain\Users\Models;

// use Illuminate\Contracts\Auth\MustVerifyEmail;
use App\Domain\Identity\Casts\EncryptedDate;
use App\Domain\Identity\Enums\UserIdentificationStatusEnum;
use App\Domain\Identity\Models\MyIdResponse;
use App\Domain\Identity\Models\UserIdentityVerification;
use App\Domain\Identity\Support\IdentityLookupHash;
use App\Domain\Legal\Models\LegalAcceptance;
use App\Domain\Users\Enums\UserStatusEnum;
use Database\Factories\UserFactory;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\SoftDeletes;
use Illuminate\Foundation\Auth\User as Authenticatable;
use Illuminate\Notifications\Notifiable;
use Illuminate\Support\Carbon;
use Illuminate\Support\Str;
use Laravel\Sanctum\HasApiTokens;
use Spatie\Permission\Traits\HasRoles;

/**
 * App\Models\User
 *
 * @property int $id
 * @property string|null $phone
 * @property string|null $first_name
 * @property string|null $last_name
 * @property string|null $middle_name
 * @property string|null $pinfl
 * @property string|null $pinfl_hash
 * @property Carbon|null $date_of_birth
 * @property string|null $gender
 * @property array<string,mixed>|null $identity_profile
 * @property-read string $full_name
 * @property string $role
 * @property UserStatusEnum $status
 * @property UserIdentificationStatusEnum $identification_status
 * @property Carbon|null $created_at
 * @property Carbon|null $updated_at
 * @property Carbon|null $deleted_at
 *
 * @method static UserFactory factory(...$parameters)
 */
class User extends Authenticatable
{
    use HasApiTokens;

    /** @use HasFactory<UserFactory> */
    use HasFactory;

    use HasRoles;
    use Notifiable;
    use SoftDeletes;

    /** @var list<string> */
    protected $appends = ['full_name'];

    /**
     * The attributes that are mass assignable.
     *
     * @var list<string>
     */
    protected $fillable = [
        'phone',
        'password',
        'first_name',
        'last_name',
        'middle_name',
        'role',
        'status',
        'identification_status',
        'identification_provider',
        'pinfl',
        'date_of_birth',
        'gender',
        'identified_at',
        'identity_profile',
    ];

    /** @var list<string> */
    protected $hidden = [
        'password',
        'remember_token',
        'middle_name',
        'pinfl',
        'pinfl_hash',
        'date_of_birth',
        'gender',
        'identity_profile',
    ];

    /**
     * Get the attributes that should be cast.
     *
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'status' => UserStatusEnum::class,
            'identification_status' => UserIdentificationStatusEnum::class,
            'password' => 'hashed',
            'middle_name' => 'encrypted',
            'pinfl' => 'encrypted',
            'date_of_birth' => EncryptedDate::class,
            'gender' => 'encrypted',
            'identified_at' => 'datetime',
            'identity_profile' => 'encrypted:array',
        ];
    }

    protected static function booted(): void
    {
        static::saving(static function (User $user): void {
            if ($user->isDirty('pinfl')) {
                $user->setAttribute('pinfl_hash', IdentityLookupHash::pinfl($user->pinfl));
            }
        });
    }

    protected static function newFactory(): UserFactory
    {
        return UserFactory::new();
    }

    public function anonymize(): void
    {
        // IMPORTANT: `phone` is commonly unique. Use a unique placeholder to avoid collisions.
        $placeholderPhone = 'deleted_'.$this->getKey().'_'.Str::uuid()->toString();

        $this->forceFill([
            'phone' => $placeholderPhone,
            'password' => null,
            'first_name' => null,
            'last_name' => null,
            'middle_name' => null,
            'pinfl' => null,
            'date_of_birth' => null,
            'gender' => null,
            'status' => UserStatusEnum::DELETED,
            'identification_status' => UserIdentificationStatusEnum::UNVERIFIED,
            'identification_provider' => null,
            'identified_at' => null,
            'identity_profile' => null,
        ])->save();
    }

    public function getFullNameAttribute(): string
    {
        $first = trim((string) $this->first_name);
        $last = trim((string) $this->last_name);

        return trim($first.' '.$last);
    }

    public function scopeWherePinfl(Builder $query, string $pinfl): Builder
    {
        return $query->where('pinfl_hash', IdentityLookupHash::pinfl($pinfl));
    }

    public function devices(): HasMany
    {
        return $this->hasMany(UserDevice::class, 'user_id');
    }

    public function balanceTotals(): HasMany
    {
        return $this->hasMany(UserBalanceTotal::class, 'user_id');
    }

    public function identityVerifications(): HasMany
    {
        return $this->hasMany(UserIdentityVerification::class, 'user_id');
    }

    public function myIdResponses(): HasMany
    {
        return $this->hasMany(MyIdResponse::class, 'user_id');
    }

    public function legalAcceptances(): HasMany
    {
        return $this->hasMany(LegalAcceptance::class, 'user_id');
    }
}
