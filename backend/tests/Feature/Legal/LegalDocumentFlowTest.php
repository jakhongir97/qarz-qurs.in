<?php

declare(strict_types=1);

namespace Tests\Feature\Legal;

use App\Domain\Legal\Models\LegalDocumentVersion;
use App\Domain\Users\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

final class LegalDocumentFlowTest extends TestCase
{
    use RefreshDatabase;

    public function test_public_auth_terms_are_versioned_and_have_a_content_hash(): void
    {
        $response = $this->getJson('/api/legal/required?context=auth')
            ->assertOk()
            ->assertJsonPath('data.context', 'auth')
            ->assertJsonPath('data.acceptance_required', true)
            ->assertJsonPath('data.required_documents.0.code', 'qarz_qurs_terms')
            ->assertJsonPath('data.required_documents.0.version', (string) config('legal.documents.qarz_qurs_terms.version'));

        $this->assertMatchesRegularExpression('/^[a-f0-9]{64}$/', (string) $response->json('data.required_documents.0.content_hash'));
        $this->assertDatabaseHas('legal_documents', [
            'code' => 'qarz_qurs_terms',
            'type' => 'public_offer',
        ]);
        $this->assertDatabaseHas('legal_document_versions', [
            'version' => (string) config('legal.documents.qarz_qurs_terms.version'),
            'is_current' => true,
        ]);
    }

    public function test_authenticated_user_can_accept_current_required_terms(): void
    {
        $user = User::factory()->create();
        Sanctum::actingAs($user);

        $this->getJson('/api/me')
            ->assertOk()
            ->assertJsonPath('legal.acceptance_required', true)
            ->assertJsonPath('legal.required_documents.0.code', 'qarz_qurs_terms');

        $version = LegalDocumentVersion::query()
            ->whereHas('document', static fn ($query) => $query->where('code', 'qarz_qurs_terms'))
            ->where('is_current', true)
            ->firstOrFail();

        $this->postJson('/api/legal/acceptances', [
            'accepted_legal_documents' => [
                [
                    'code' => 'qarz_qurs_terms',
                    'version' => $version->version,
                    'content_hash' => $version->content_hash,
                ],
            ],
            'device_id' => 'ios-device-1',
            'app_version' => '1.0.0',
            'locale' => 'en',
        ])->assertCreated()
            ->assertJsonPath('data.accepted_documents.0.code', 'qarz_qurs_terms')
            ->assertJsonPath('data.legal.acceptance_required', false);

        $this->assertDatabaseHas('legal_acceptances', [
            'user_id' => $user->id,
            'legal_document_version_id' => $version->id,
            'context' => 'app',
            'device_id' => 'ios-device-1',
            'app_version' => '1.0.0',
            'locale' => 'en',
            'content_hash' => $version->content_hash,
        ]);

        $this->getJson('/api/me')
            ->assertOk()
            ->assertJsonPath('legal.acceptance_required', false);
    }

    public function test_new_required_terms_version_requires_reacceptance(): void
    {
        $user = User::factory()->create();
        Sanctum::actingAs($user);

        $version = LegalDocumentVersion::query()
            ->whereHas('document', static fn ($query) => $query->where('code', 'qarz_qurs_terms'))
            ->where('is_current', true)
            ->first();

        if (! $version) {
            $this->getJson('/api/legal/required?context=auth')->assertOk();
            $version = LegalDocumentVersion::query()
                ->whereHas('document', static fn ($query) => $query->where('code', 'qarz_qurs_terms'))
                ->where('is_current', true)
                ->firstOrFail();
        }

        $this->postJson('/api/legal/acceptances', [
            'accepted_legal_documents' => [
                [
                    'code' => 'qarz_qurs_terms',
                    'version' => $version->version,
                    'content_hash' => $version->content_hash,
                ],
            ],
        ])->assertCreated()
            ->assertJsonPath('data.legal.acceptance_required', false);

        $documents = config('legal.documents');
        $documents['qarz_qurs_terms']['version'] = '2026-06-01';
        $documents['qarz_qurs_terms']['body'] .= "\n\nUpdated terms require renewed acceptance.";
        config()->set('legal.documents', $documents);

        $this->getJson('/api/me')
            ->assertOk()
            ->assertJsonPath('legal.acceptance_required', true)
            ->assertJsonPath('legal.required_documents.0.code', 'qarz_qurs_terms')
            ->assertJsonPath('legal.required_documents.0.version', '2026-06-01');
    }
}
