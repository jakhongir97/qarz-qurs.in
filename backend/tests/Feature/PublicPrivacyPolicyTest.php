<?php

declare(strict_types=1);

namespace Tests\Feature;

use Tests\TestCase;

final class PublicPrivacyPolicyTest extends TestCase
{
    public function test_privacy_notice_is_public_and_contains_version_and_contact(): void
    {
        config()->set('legal.privacy_contact_email', 'privacy@example.test');

        $this->get('/privacy')
            ->assertOk()
            ->assertHeader('Cache-Control', 'public, max-age=300')
            ->assertSee('Qarz-Qurs Terms, Privacy Notice, and Personal Data Consent')
            ->assertSee('Version 2026-07-28')
            ->assertSee('privacy@example.test')
            ->assertSee('Contact sync is optional');
    }

    public function test_support_page_is_public_and_has_a_contact_method(): void
    {
        config()->set('legal.privacy_contact_email', 'support@example.test');

        $this->get('/support')
            ->assertOk()
            ->assertHeader('Cache-Control', 'public, max-age=300')
            ->assertSee('Qarz-Qurs Support')
            ->assertSee('support@example.test');
    }
}
