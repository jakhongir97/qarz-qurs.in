<?php

declare(strict_types=1);

namespace App\Domain\Contacts\Actions;

use App\Domain\Contacts\Models\ContactLink;
use App\Domain\Contacts\Support\ContactPhoneNormalizer;
use App\Domain\Identity\Enums\UserIdentificationStatusEnum;
use App\Domain\Shared\Exceptions\DomainException;
use App\Domain\Users\Enums\UserStatusEnum;
use App\Domain\Users\Models\User;
use Illuminate\Support\Facades\DB;

final class SyncContactsAction
{
    public function execute(int $ownerId, array $phones): void
    {
        $normalizedPhones = array_map(
            static fn ($phone): ?string => ContactPhoneNormalizer::normalize($phone),
            $phones,
        );

        if (in_array(null, $normalizedPhones, true)) {
            throw new DomainException(
                message: 'One or more phone numbers are invalid.',
                status: 422,
                codeKey: 'contact.phone_invalid'
            );
        }

        $normalizedPhones = array_values(array_unique($normalizedPhones));

        DB::transaction(static function () use ($ownerId, $normalizedPhones): void {
            User::query()->whereKey($ownerId)->lockForUpdate()->first();

            $matchedUserIds = $normalizedPhones === []
                ? []
                : User::query()
                    ->whereIn('phone', $normalizedPhones)
                    ->where('id', '!=', $ownerId)
                    ->where('status', UserStatusEnum::ACTIVE)
                    ->where('identification_status', UserIdentificationStatusEnum::VERIFIED)
                    ->pluck('id')
                    ->map(static fn ($id): int => (int) $id)
                    ->all();

            ContactLink::query()
                ->where('owner_id', $ownerId)
                ->where('source', ContactLink::SOURCE_ADDRESS_BOOK)
                ->when(
                    $matchedUserIds !== [],
                    static fn ($query) => $query->whereNotIn('contact_user_id', $matchedUserIds),
                )
                ->delete();

            if ($matchedUserIds === []) {
                return;
            }

            $now = now();
            ContactLink::query()->insertOrIgnore(array_map(
                static fn (int $contactUserId): array => [
                    'owner_id' => $ownerId,
                    'contact_user_id' => $contactUserId,
                    'source' => ContactLink::SOURCE_ADDRESS_BOOK,
                    'created_at' => $now,
                    'updated_at' => $now,
                ],
                $matchedUserIds,
            ));
        });
    }
}
