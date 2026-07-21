<?php

declare(strict_types=1);

namespace App\Domain\Contacts\Actions;

use App\Domain\Contacts\Models\ContactInvite;
use App\Domain\Contacts\Support\ContactPhoneNormalizer;
use App\Domain\Shared\Exceptions\DomainException;

final class InviteContactAction
{
    public function execute(int $inviterId, string $phone): string
    {
        $normalizedPhone = ContactPhoneNormalizer::normalize($phone);

        if ($normalizedPhone === null) {
            throw new DomainException(
                message: 'Invalid phone number.',
                status: 422,
                codeKey: 'contact.phone_invalid'
            );
        }

        $token = bin2hex(random_bytes(32));

        ContactInvite::query()->create([
            'inviter_id' => $inviterId,
            'invited_phone' => $normalizedPhone,
            'token_hash' => hash('sha256', $token),
            'expires_at' => now()->addDays(max(1, (int) config('contacts.invite_expires_days', 7))),
        ]);

        return rtrim((string) config('app.url'), '/').'/invite/'.$token;
    }
}
