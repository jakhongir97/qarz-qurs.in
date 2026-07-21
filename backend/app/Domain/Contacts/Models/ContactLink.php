<?php

declare(strict_types=1);

namespace App\Domain\Contacts\Models;

use App\Domain\Users\Models\User;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Support\Carbon;

/**
 * @property int $id
 * @property int $owner_id
 * @property int $contact_user_id
 * @property string $source
 * @property Carbon|null $created_at
 * @property Carbon|null $updated_at
 *
 * @property-read User $owner
 * @property-read User $contactUser
 */
final class ContactLink extends Model
{
    public const SOURCE_ADDRESS_BOOK = 'address_book';

    public const SOURCE_INVITE = 'invite';

    protected $table = 'contact_links';

    protected $fillable = [
        'owner_id',
        'contact_user_id',
        'source',
    ];

    public function owner(): BelongsTo
    {
        return $this->belongsTo(User::class, 'owner_id');
    }

    public function contactUser(): BelongsTo
    {
        return $this->belongsTo(User::class, 'contact_user_id');
    }
}
