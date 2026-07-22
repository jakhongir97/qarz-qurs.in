<?php

declare(strict_types=1);

namespace Tests\Feature\Shared;

use App\Domain\Users\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

final class GetEnumsCapabilitiesTest extends TestCase
{
    use RefreshDatabase;

    public function test_enums_exposes_stable_product_capabilities_and_legacy_payment_alias(): void
    {
        config()->set('payments.features.direct_enabled', false);
        config()->set('obligations.consolidation.enabled', true);
        Sanctum::actingAs(User::factory()->create());

        $this->getJson('/api/enums')
            ->assertOk()
            ->assertJsonPath('payments.features.direct_enabled', false)
            ->assertJsonPath('features.payments.direct_enabled', false)
            ->assertJsonPath('features.payments.cash_payment_recovery_enabled', true)
            ->assertJsonPath('features.obligation_consolidation.enabled', true)
            ->assertJsonPath('features.activity_export.csv_enabled', true)
            ->assertJsonPath('features.activity_export.pdf_enabled', false);
    }
}
