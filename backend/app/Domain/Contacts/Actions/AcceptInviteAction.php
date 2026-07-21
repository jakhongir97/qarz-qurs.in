<?php

declare(strict_types=1);

namespace App\Domain\Contacts\Actions;

use App\Domain\Contacts\Models\ContactInvite;
use App\Domain\Contacts\Models\ContactLink;
use App\Domain\Contacts\Support\ContactPhoneNormalizer;
use App\Domain\Pairs\Actions\GetOrCreatePairAction;
use App\Domain\Shared\Exceptions\DomainException;
use App\Domain\Users\Models\User;
use Illuminate\Support\Facades\DB;

final readonly class AcceptInviteAction
{
    public function __construct(
        private GetOrCreatePairAction $getOrCreatePair,
    ) {}

    /**
     * @return array{inviter_id:int,pair_id:int}
     */
    public function execute(string $tokenOrLink, int $acceptingUserId, string $acceptingPhone): array
    {
        $token = $this->tokenFromInput($tokenOrLink);
        $normalizedPhone = ContactPhoneNormalizer::normalize($acceptingPhone);

        if ($token === null || $normalizedPhone === null) {
            $this->invalidInvite();
        }

        return DB::transaction(function () use ($token, $normalizedPhone, $acceptingUserId): array {
            /** @var ContactInvite|null $invite */
            $invite = ContactInvite::query()
                ->where('token_hash', hash('sha256', $token))
                ->lockForUpdate()
                ->first();

            if ($invite === null) {
                $this->invalidInvite();
            }

            if ($invite->invited_phone !== $normalizedPhone || (int) $invite->inviter_id === $acceptingUserId) {
                throw new DomainException(
                    message: 'This invitation is not valid for the current account.',
                    status: 403,
                    codeKey: 'contact.invite_account_mismatch'
                );
            }

            if ($invite->accepted_user_id !== null && (int) $invite->accepted_user_id !== $acceptingUserId) {
                $this->invalidInvite();
            }

            if ($invite->accepted_user_id === null && $invite->expires_at->isPast()) {
                $this->invalidInvite();
            }

            $contactOwnerIds = [(int) $invite->inviter_id, $acceptingUserId];
            sort($contactOwnerIds, SORT_NUMERIC);
            User::withTrashed()
                ->whereIn('id', $contactOwnerIds)
                ->orderBy('id')
                ->lockForUpdate()
                ->get(['id']);

            ContactLink::query()->updateOrCreate([
                'owner_id' => (int) $invite->inviter_id,
                'contact_user_id' => $acceptingUserId,
            ], [
                'source' => ContactLink::SOURCE_INVITE,
            ]);
            ContactLink::query()->updateOrCreate([
                'owner_id' => $acceptingUserId,
                'contact_user_id' => (int) $invite->inviter_id,
            ], [
                'source' => ContactLink::SOURCE_INVITE,
            ]);

            $pair = $this->getOrCreatePair->execute((int) $invite->inviter_id, $acceptingUserId);

            if ($invite->accepted_at === null) {
                $invite->forceFill([
                    'accepted_user_id' => $acceptingUserId,
                    'accepted_at' => now(),
                ])->save();
            }

            return [
                'inviter_id' => (int) $invite->inviter_id,
                'pair_id' => (int) $pair->id,
            ];
        });
    }

    private function tokenFromInput(string $value): ?string
    {
        $trimmed = trim($value);
        $path = parse_url($trimmed, PHP_URL_PATH);
        $candidate = is_string($path) && str_contains($path, '/')
            ? basename($path)
            : $trimmed;

        return preg_match('/^[a-f0-9]{64}$/i', $candidate) === 1 ? strtolower($candidate) : null;
    }

    private function invalidInvite(): never
    {
        throw new DomainException(
            message: 'Invitation is invalid or expired.',
            status: 404,
            codeKey: 'contact.invite_invalid'
        );
    }
}
