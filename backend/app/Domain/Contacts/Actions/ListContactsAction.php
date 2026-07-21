<?php

declare(strict_types=1);

namespace App\Domain\Contacts\Actions;

use App\Domain\Contacts\Models\ContactLink;
use App\Domain\Identity\Enums\UserIdentificationStatusEnum;
use App\Domain\Users\Enums\UserStatusEnum;
use Illuminate\Support\Collection;

final class ListContactsAction
{
    /**
     * List matched contacts for the given owner.
     */
    public function execute(int $ownerId): Collection
    {
        return ContactLink::query()
            ->with('contactUser:id,phone,first_name,last_name')
            ->where('owner_id', $ownerId)
            ->whereHas('contactUser', static function ($query): void {
                $query
                    ->where('status', UserStatusEnum::ACTIVE)
                    ->where('identification_status', UserIdentificationStatusEnum::VERIFIED);
            })
            ->latest('id')
            ->get();
    }
}
