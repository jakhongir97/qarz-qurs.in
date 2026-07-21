<?php

declare(strict_types=1);

namespace Tests\Feature\Admin;

use App\Domain\Admin\Actions\FeatureFlagResolver;
use App\Domain\Admin\Actions\SyncFeatureFlagsAction;
use App\Domain\Debts\Enums\DebtModeEnum;
use App\Domain\Debts\Enums\DebtStatusEnum;
use App\Domain\Obligations\Enums\ObligationSourceTypeEnum;
use App\Domain\Obligations\Enums\ObligationStatusEnum;
use App\Domain\Payments\Actions\EnsurePaymentFeatureEnabledAction;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Enums\SplitTypeEnum;
use App\Domain\Users\Enums\UserStatusEnum;
use App\Domain\Users\Models\User;
use Database\Seeders\AdminRoleSeeder;
use Illuminate\Contracts\Console\Kernel as ConsoleKernel;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\File;
use Illuminate\Support\Facades\Hash;
use Inertia\Testing\AssertableInertia as Assert;
use Tests\TestCase;

final class AdminDashboardTest extends TestCase
{
    use RefreshDatabase;

    public function test_admin_dashboard_has_real_login_page(): void
    {
        $this->followingRedirects()
            ->get('/admin')
            ->assertOk()
            ->assertSee('Admin Login')
            ->assertSee('Phone')
            ->assertSee('Password');
    }

    public function test_admin_login_page_supports_ru_and_uz(): void
    {
        $this->get('/admin/login?locale=ru')
            ->assertOk()
            ->assertSee('Вход в админ-панель')
            ->assertSee('Телефон')
            ->assertSee('Пароль');

        $this->get('/admin/login?locale=uz')
            ->assertOk()
            ->assertSee('Admin kirish')
            ->assertSee('Telefon')
            ->assertSee('Parol');
    }

    public function test_admin_can_login_with_session_and_use_dashboard_api(): void
    {
        $this->seed(AdminRoleSeeder::class);

        $admin = User::factory()->create([
            'phone' => '998901371500',
            'password' => 'very-secret-password',
        ]);
        $admin->assignRole('super_admin');

        $this->post('/admin/login', [
            'phone' => '998901371500',
            'password' => 'very-secret-password',
        ])->assertRedirect('/admin');

        $this->get('/admin')
            ->assertOk()
            ->assertInertia(fn (Assert $page) => $page
                ->component('AdminDashboard')
                ->where('currentView', 'overview')
                ->where('translations.nav.overview', 'Overview')
                ->where('translations.nav.audit', 'Audit')
                ->where('translations.nav.legal', 'Terms')
                ->where('translations.nav.jobs', 'Jobs')
                ->where('translations.nav.logs', 'Logs')
                ->where('urls.admin', 'http://localhost/admin')
                ->where('urls.apiBaseUrl', 'http://localhost/admin/api')
                ->where('urls.login', 'http://localhost/admin/login')
                ->where('can.viewLegalDocuments', true)
                ->where('can.viewJobs', true)
                ->where('can.freshDatabase', false)
            )
            ->assertDontSee('Admin API token');

        $adminComponent = File::get(resource_path('js/pages/AdminDashboard.vue'));
        $this->assertLessThan(strpos($adminComponent, "t('nav.legal'"), strpos($adminComponent, "t('nav.features'"));
        $this->assertLessThan(strpos($adminComponent, "t('nav.audit'"), strpos($adminComponent, "t('nav.legal'"));
        $this->assertLessThan(strpos($adminComponent, "t('nav.jobs'"), strpos($adminComponent, "t('nav.audit'"));
        $this->assertLessThan(strpos($adminComponent, "t('nav.logs'"), strpos($adminComponent, "t('nav.jobs'"));

        $this->getJson('/admin/api/dashboard/summary')
            ->assertOk()
            ->assertJsonPath('data.users.total', 1);
    }

    public function test_admin_dashboard_and_feature_flags_use_session_locale(): void
    {
        $this->seed(AdminRoleSeeder::class);

        $admin = User::factory()->create([
            'phone' => '998901371500',
            'password' => 'very-secret-password',
        ]);
        $admin->assignRole('super_admin');

        $this->post('/admin/login', [
            'phone' => '998901371500',
            'password' => 'very-secret-password',
        ])->assertRedirect('/admin');

        $this->get('/admin?locale=ru')
            ->assertOk()
            ->assertInertia(fn (Assert $page) => $page
                ->component('AdminDashboard')
                ->where('locale', 'ru')
                ->where('translations.nav.users', 'Пользователи')
                ->where('translations.dashboard.logout', 'Выйти')
            );

        $this->getJson('/admin/api/feature-flags')
            ->assertOk()
            ->assertJsonPath('data.0.name', 'Консолидация обязательств в паре');
    }

    public function test_admin_dashboard_renders_requested_localized_view(): void
    {
        $this->seed(AdminRoleSeeder::class);

        $admin = User::factory()->create([
            'phone' => '998901371500',
            'password' => 'very-secret-password',
        ]);
        $admin->assignRole('super_admin');

        $this->post('/admin/login', [
            'phone' => '998901371500',
            'password' => 'very-secret-password',
        ])->assertRedirect('/admin');

        $this->get('/admin?locale=ru&view=features')
            ->assertOk()
            ->assertInertia(fn (Assert $page) => $page
                ->component('AdminDashboard')
                ->where('currentView', 'features')
                ->where('locale', 'ru')
                ->where('translations.views.features', 'Функции')
                ->where('locales.en', 'Английский')
                ->where('locales.ru', 'Русский')
                ->where('locales.uz', 'Узбекский')
            );
    }

    public function test_admin_dashboard_renders_account_view(): void
    {
        $this->seed(AdminRoleSeeder::class);

        $admin = User::factory()->create([
            'phone' => '998901371500',
            'password' => 'very-secret-password',
        ]);
        $admin->assignRole('super_admin');

        $this->actingAs($admin);

        $this->get('/admin?locale=en&view=account')
            ->assertOk()
            ->assertInertia(fn (Assert $page) => $page
                ->component('AdminDashboard')
                ->where('currentView', 'account')
                ->where('translations.views.account', 'Account')
                ->where('translations.account.update_password', 'Update password')
            );
    }

    public function test_admin_can_view_legal_documents_control(): void
    {
        $this->seed(AdminRoleSeeder::class);

        $admin = User::factory()->create();
        $admin->assignRole('super_admin');

        $this->actingAs($admin);

        $this->get('/admin?locale=en&view=legal')
            ->assertOk()
            ->assertInertia(fn (Assert $page) => $page
                ->component('AdminDashboard')
                ->where('currentView', 'legal')
                ->where('translations.nav.legal', 'Terms')
                ->where('translations.legal.add_terms', 'Add terms')
                ->where('translations.legal.download_pdf', 'Download PDF')
                ->where('can.updateLegalDocuments', true)
                ->where('can.viewLegalDocuments', true)
            );

        $response = $this->actingAs($admin)
            ->getJson('/admin/api/legal-documents')
            ->assertOk()
            ->assertJsonCount(1, 'data.documents')
            ->assertJsonPath('data.documents.0.code', 'qarz_qurs_terms')
            ->assertJsonPath('data.documents.0.current_version.version', (string) config('legal.documents.qarz_qurs_terms.version'))
            ->assertJsonPath('data.documents.0.required_contexts.0', 'auth')
            ->assertJsonPath('data.contexts.0.name', 'auth');

        $downloadPath = parse_url((string) $response->json('data.documents.0.versions.0.download_url'), PHP_URL_PATH);

        $download = $this->actingAs($admin)
            ->get($downloadPath)
            ->assertOk()
            ->assertHeader('content-type', 'application/pdf')
            ->assertHeader('content-disposition', 'attachment; filename="qarz-qurs-terms-'.config('legal.documents.qarz_qurs_terms.version').'.pdf"');

        $this->assertStringStartsWith('%PDF-', (string) $download->getContent());

        $created = $this->actingAs($admin)
            ->postJson('/admin/api/legal-documents', [
                'title' => 'May Terms',
                'version' => '2026-05-04',
                'acceptance_text' => 'I read and agree to the May Terms.',
                'summary' => "Admin-created terms\nPDF enabled",
                'body' => 'These are admin-created May Terms for dashboard testing.',
                'activate' => false,
            ])
            ->assertCreated()
            ->assertJsonPath('data.code', 'may_terms')
            ->assertJsonPath('data.is_active', false)
            ->json('data');

        $this->assertDatabaseHas('legal_documents', [
            'code' => 'may_terms',
            'active_slot' => null,
        ]);

        $this->actingAs($admin)
            ->putJson('/admin/api/legal-documents/'.$created['id'].'/activate')
            ->assertOk()
            ->assertJsonPath('data.code', 'may_terms')
            ->assertJsonPath('data.is_active', true);

        $this->assertDatabaseHas('legal_documents', [
            'code' => 'may_terms',
            'active_slot' => 'terms',
        ]);
        $this->assertSame(1, DB::table('legal_documents')->where('active_slot', 'terms')->count());

        $this->getJson('/api/legal/required?context=auth')
            ->assertOk()
            ->assertJsonPath('data.required_documents.0.code', 'may_terms')
            ->assertJsonPath('data.required_documents.0.version', '2026-05-04');

        $this->actingAs($admin)
            ->putJson('/admin/api/legal-documents/'.$created['id'].'/deactivate')
            ->assertOk()
            ->assertJsonPath('data.code', 'qarz_qurs_terms')
            ->assertJsonPath('data.is_active', true);

        $this->assertSame(1, DB::table('legal_documents')->where('active_slot', 'terms')->count());
    }

    public function test_admin_can_update_own_password_with_current_password(): void
    {
        $this->seed(AdminRoleSeeder::class);

        $admin = User::factory()->create([
            'password' => 'Current-password-123!',
        ]);
        $admin->assignRole('super_admin');

        $this->actingAs($admin);

        $this->putJson('/admin/api/account/password', [
            'current_password' => 'Current-password-123!',
            'password' => 'New-password-456!',
            'password_confirmation' => 'New-password-456!',
        ])->assertOk()
            ->assertJsonPath('message', 'Password updated.');

        $this->assertTrue(Hash::check('New-password-456!', $admin->fresh()->password));
        $this->assertDatabaseHas('activity_log', [
            'log_name' => 'admin',
            'event' => 'admin_password_changed',
        ]);
    }

    public function test_fresh_database_control_is_visible_only_in_allowed_environments(): void
    {
        $this->seed(AdminRoleSeeder::class);

        $admin = User::factory()->create();
        $admin->assignRole('super_admin');

        $this->actingAs($admin);

        $this->get('/admin')
            ->assertOk()
            ->assertInertia(fn (Assert $page) => $page
                ->component('AdminDashboard')
                ->where('can.freshDatabase', false)
            );

        $this->app->detectEnvironment(static fn (): string => 'local');

        $this->get('/admin')
            ->assertOk()
            ->assertInertia(fn (Assert $page) => $page
                ->component('AdminDashboard')
                ->where('can.freshDatabase', true)
            );
    }

    public function test_super_admin_can_fresh_database_in_local_with_typed_confirmation(): void
    {
        $this->app->detectEnvironment(static fn (): string => 'local');
        $this->seed(AdminRoleSeeder::class);

        $password = 'Current-password-123!';
        $admin = User::factory()->create([
            'phone' => '998901371500',
            'password' => $password,
            'first_name' => 'Jamshiddin',
            'last_name' => 'Ismailov',
        ]);
        $admin->assignRole('super_admin');
        $secondSuperAdmin = User::factory()->create([
            'phone' => '998901111111',
            'first_name' => 'Second',
            'last_name' => 'Admin',
        ]);
        $secondSuperAdmin->assignRole('super_admin');
        $regularUser = User::factory()->create([
            'phone' => '998909999999',
        ]);

        $this->actingAs($admin);

        $this->postFreshDatabase([
            'confirmation' => 'wrong',
        ])->assertUnprocessable()
            ->assertJsonValidationErrors('confirmation');

        $this->mock(ConsoleKernel::class, function ($mock) use ($admin, $secondSuperAdmin, $regularUser): void {
            $mock->shouldReceive('call')
                ->once()
                ->with('migrate:fresh', [
                    '--force' => true,
                ])
                ->andReturnUsing(function () use ($admin, $secondSuperAdmin, $regularUser): int {
                    $admin->roles()->detach();
                    $admin->forceDelete();
                    $secondSuperAdmin->roles()->detach();
                    $secondSuperAdmin->forceDelete();
                    $regularUser->forceDelete();

                    return 0;
                });

            $mock->shouldReceive('call')
                ->once()
                ->with('db:seed', [
                    '--class' => AdminRoleSeeder::class,
                    '--force' => true,
                ])
                ->andReturn(0);
        });

        $this->postFreshDatabase([
            'confirmation' => 'FRESH DATABASE',
        ])->assertOk()
            ->assertJsonPath('message', 'Database refreshed. Super admin account restored. Please sign in again.');

        $restoredAdmin = User::query()
            ->where('phone', '998901371500')
            ->firstOrFail();

        $this->assertSame('Jamshiddin', $restoredAdmin->first_name);
        $this->assertTrue(Hash::check($password, (string) $restoredAdmin->password));
        $this->assertTrue($restoredAdmin->hasRole('super_admin'));
        $this->assertDatabaseHas('users', [
            'phone' => '998901111111',
            'first_name' => 'Second',
        ]);
        $this->assertDatabaseMissing('users', [
            'phone' => '998909999999',
        ]);
        $this->assertDatabaseCount('users', 2);
    }

    public function test_fresh_database_route_is_hidden_outside_local_and_dev(): void
    {
        $this->seed(AdminRoleSeeder::class);
        $this->app->detectEnvironment(static fn (): string => 'production');

        $admin = User::factory()->create();
        $admin->assignRole('super_admin');

        $this->actingAs($admin);

        $this->mock(ConsoleKernel::class, function ($mock): void {
            $mock->shouldReceive('call')->never();
        });

        $this->postFreshDatabase([
            'confirmation' => 'FRESH DATABASE',
        ])->assertNotFound();
    }

    public function test_non_super_admin_cannot_fresh_database(): void
    {
        $this->app->detectEnvironment(static fn (): string => 'local');
        $this->seed(AdminRoleSeeder::class);

        $admin = User::factory()->create();
        $admin->assignRole('admin');

        $this->actingAs($admin);

        $this->postFreshDatabase([
            'confirmation' => 'FRESH DATABASE',
        ])->assertForbidden();
    }

    public function test_admin_cannot_update_password_with_wrong_current_password(): void
    {
        $this->seed(AdminRoleSeeder::class);

        $admin = User::factory()->create([
            'password' => 'Current-password-123!',
        ]);
        $admin->assignRole('super_admin');

        $this->actingAs($admin);

        $this->putJson('/admin/api/account/password', [
            'current_password' => 'wrong-password',
            'password' => 'New-password-456!',
            'password_confirmation' => 'New-password-456!',
        ])->assertUnprocessable()
            ->assertJsonValidationErrors('current_password');

        $this->assertTrue(Hash::check('Current-password-123!', $admin->fresh()->password));
    }

    public function test_admin_password_update_requires_complex_password(): void
    {
        $this->seed(AdminRoleSeeder::class);

        $admin = User::factory()->create([
            'password' => 'Current-password-123!',
        ]);
        $admin->assignRole('super_admin');

        $this->actingAs($admin);

        $this->putJson('/admin/api/account/password', [
            'current_password' => 'Current-password-123!',
            'password' => 'weakpass',
            'password_confirmation' => 'weakpass',
        ])->assertUnprocessable()
            ->assertJsonValidationErrors('password');

        $this->assertTrue(Hash::check('Current-password-123!', $admin->fresh()->password));
    }

    public function test_admin_password_update_requires_sixteen_characters(): void
    {
        $this->seed(AdminRoleSeeder::class);

        $admin = User::factory()->create([
            'password' => 'Current-password-123!',
        ]);
        $admin->assignRole('super_admin');

        $this->actingAs($admin);

        $this->putJson('/admin/api/account/password', [
            'current_password' => 'Current-password-123!',
            'password' => 'Abcdefghijk1!23',
            'password_confirmation' => 'Abcdefghijk1!23',
        ])->assertUnprocessable()
            ->assertJsonValidationErrors('password');

        $this->assertTrue(Hash::check('Current-password-123!', $admin->fresh()->password));
    }

    public function test_non_admin_user_cannot_login_to_admin_dashboard(): void
    {
        User::factory()->create([
            'phone' => '998901111111',
            'password' => 'very-secret-password',
        ]);

        $this->from('/admin/login')
            ->post('/admin/login', [
                'phone' => '998901111111',
                'password' => 'very-secret-password',
            ])
            ->assertRedirect('/admin/login')
            ->assertSessionHasErrors('phone');
    }

    public function test_regular_user_cannot_access_admin_summary(): void
    {
        $this->seed(AdminRoleSeeder::class);

        $this->actingAs(User::factory()->create());

        $this->getJson('/admin/api/dashboard/summary')
            ->assertForbidden();
    }

    public function test_admin_routes_are_not_exposed_under_public_api_prefix(): void
    {
        $this->seed(AdminRoleSeeder::class);

        $admin = User::factory()->create();
        $admin->assignRole('super_admin');

        $this->actingAs($admin);

        $this->getJson('/api/admin/dashboard/summary')
            ->assertNotFound();
    }

    public function test_admin_can_view_summary_and_users(): void
    {
        $this->seed(AdminRoleSeeder::class);

        $admin = User::factory()->create(['first_name' => 'Admin']);
        $admin->assignRole('super_admin');

        User::factory()->create([
            'first_name' => 'Ali',
            'last_name' => 'Valiyev',
            'phone' => '998901111111',
        ]);

        $this->actingAs($admin);

        $this->getJson('/admin/api/dashboard/summary')
            ->assertOk()
            ->assertJsonPath('data.users.total', 2)
            ->assertJsonStructure([
                'data' => [
                    'users',
                    'obligations',
                    'cash_payments',
                    'approvals',
                    'borrow_requests',
                    'consolidations',
                    'system',
                ],
            ]);

        $this->getJson('/admin/api/users?search=Ali')
            ->assertOk()
            ->assertJsonPath('data.0.phone', '998901111111');
    }

    public function test_admin_can_select_overdue_bucket_details(): void
    {
        $this->seed(AdminRoleSeeder::class);

        $admin = User::factory()->create();
        $admin->assignRole('super_admin');
        $debtor = User::factory()->create([
            'first_name' => 'Ali',
            'last_name' => 'Valiyev',
            'phone' => '998901111111',
        ]);
        $creditor = User::factory()->create([
            'first_name' => 'Vali',
            'last_name' => 'Karimov',
            'phone' => '998902222222',
        ]);

        $matchingDebtId = DB::table('debts')->insertGetId([
            'scope_type' => ScopeTypeEnum::PAIR->value,
            'scope_id' => 1,
            'creator_id' => $creditor->id,
            'borrower_id' => $debtor->id,
            'mode' => DebtModeEnum::REPAY_EXACT->value,
            'currency_code' => 'UZS',
            'title' => 'Laptop loan',
            'period' => 'April 2026',
            'due_date' => now()->subDays(45)->toDateString(),
            'split_type' => SplitTypeEnum::CUSTOM->value,
            'status' => DebtStatusEnum::ACTIVE->value,
            'created_at' => now(),
            'updated_at' => now(),
        ]);

        DB::table('obligations')->insert([
            [
                'scope_type' => ScopeTypeEnum::PAIR->value,
                'scope_id' => 1,
                'source_type' => ObligationSourceTypeEnum::DEBT->value,
                'source_id' => $matchingDebtId,
                'creditor_id' => $creditor->id,
                'debtor_id' => $debtor->id,
                'amount' => 1_200_000,
                'currency_code' => 'UZS',
                'status' => ObligationStatusEnum::OPEN->value,
                'created_at' => now(),
                'updated_at' => now(),
            ],
        ]);

        $this->actingAs($admin);

        $this->getJson('/admin/api/overdue-obligations?bucket=31_60')
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.source_title', 'Laptop loan')
            ->assertJsonPath('data.0.source_period', 'April 2026')
            ->assertJsonPath('data.0.debtor.name', 'Ali Valiyev')
            ->assertJsonPath('data.0.creditor.name', 'Vali Karimov')
            ->assertJsonPath('data.0.remaining_amount', '12000.00')
            ->assertJsonPath('data.0.days_overdue', 45);
    }

    public function test_admin_feature_flag_update_changes_payment_gate(): void
    {
        $this->seed(AdminRoleSeeder::class);

        $admin = User::factory()->create();
        $admin->assignRole('super_admin');

        app(SyncFeatureFlagsAction::class)->execute();

        $this->actingAs($admin);

        $this->putJson('/admin/api/feature-flags/payments.direct_cash_enabled', [
            'enabled' => false,
            'reason' => 'maintenance',
        ])->assertOk()
            ->assertJsonPath('data.enabled', false);

        $this->assertFalse(app(EnsurePaymentFeatureEnabledAction::class)->directPaymentsEnabled());
        $this->assertFalse(app(FeatureFlagResolver::class)->enabled('payments.direct_cash_enabled', true));

        $this->assertDatabaseHas('activity_log', [
            'log_name' => 'admin',
            'event' => 'feature_flag_updated',
        ]);
    }

    public function test_admin_feature_flag_update_controls_pair_legalization_requirement(): void
    {
        config()->set('obligations.legalization.pair_required', false);

        $this->seed(AdminRoleSeeder::class);

        $admin = User::factory()->create();
        $admin->assignRole('super_admin');

        app(SyncFeatureFlagsAction::class)->execute();

        $this->actingAs($admin);

        $this->getJson('/admin/api/feature-flags')
            ->assertOk()
            ->assertJsonFragment([
                'key' => 'obligations.legalization.pair_required',
                'enabled' => false,
                'default_enabled' => false,
            ]);

        $this->putJson('/admin/api/feature-flags/obligations.legalization.pair_required', [
            'enabled' => true,
            'reason' => 'require legal evidence during rollout',
        ])->assertOk()
            ->assertJsonPath('data.key', 'obligations.legalization.pair_required')
            ->assertJsonPath('data.enabled', true);

        $this->assertTrue(app(FeatureFlagResolver::class)->enabled('obligations.legalization.pair_required', false));
    }

    public function test_horizon_dashboard_is_admin_protected(): void
    {
        $this->seed(AdminRoleSeeder::class);

        $admin = User::factory()->create();
        $admin->assignRole('super_admin');

        $this->actingAs($admin)
            ->get('/horizon')
            ->assertOk()
            ->assertSee('Horizon');

        $this->actingAs(User::factory()->create())
            ->get('/horizon')
            ->assertForbidden();
    }

    public function test_admin_jobs_navigation_goes_directly_to_horizon(): void
    {
        $this->seed(AdminRoleSeeder::class);

        $admin = User::factory()->create();
        $admin->assignRole('super_admin');

        $this->actingAs($admin);

        $this->get('/admin')
            ->assertOk()
            ->assertInertia(fn (Assert $page) => $page
                ->component('AdminDashboard')
                ->where('urls.horizon', 'http://localhost/horizon')
                ->where('can.viewJobs', true)
            );

        $adminComponent = File::get(resource_path('js/pages/AdminDashboard.vue'));
        $this->assertStringContainsString('target="_blank"', $adminComponent);
        $this->assertStringContainsString('rel="noopener"', $adminComponent);
        $this->assertStringNotContainsString('id="view-jobs"', $adminComponent);

        $this->get('/admin?view=jobs')
            ->assertRedirect('/horizon');
    }

    public function test_admin_can_change_user_status_with_audit_log(): void
    {
        config()->set('session.driver', 'database');
        $this->seed(AdminRoleSeeder::class);

        $admin = User::factory()->create();
        $admin->assignRole('super_admin');
        $user = User::factory()->create(['remember_token' => 'existing-remember-token']);
        $user->createToken('existing-session');
        DB::table('sessions')->insert([
            'id' => 'blocked-user-session',
            'user_id' => $user->id,
            'ip_address' => '127.0.0.1',
            'user_agent' => 'test',
            'payload' => 'test',
            'last_activity' => now()->timestamp,
        ]);

        $this->actingAs($admin);

        $this->putJson("/admin/api/users/{$user->id}/status", [
            'status' => UserStatusEnum::BLOCKED->value,
            'reason' => 'risk review',
        ])->assertOk()
            ->assertJsonPath('data.status.value', UserStatusEnum::BLOCKED->value);

        $this->assertDatabaseHas('users', [
            'id' => $user->id,
            'status' => UserStatusEnum::BLOCKED->value,
        ]);
        $this->assertDatabaseHas('activity_log', [
            'log_name' => 'admin',
            'event' => 'user_status_updated',
        ]);
        $this->assertCount(0, $user->tokens()->get());
        $this->assertDatabaseMissing('sessions', ['user_id' => $user->id]);
        $this->assertNotSame('existing-remember-token', $user->refresh()->getRememberToken());
    }

    public function test_inactive_admin_session_is_rejected_on_every_privileged_surface(): void
    {
        $this->seed(AdminRoleSeeder::class);

        $admin = User::factory()->create(['status' => UserStatusEnum::SUSPENDED]);
        $admin->assignRole('super_admin');

        foreach (['/admin', '/horizon', '/log-viewer', '/log-viewer/api/files'] as $uri) {
            $this->actingAs($admin);
            $this->get($uri)->assertForbidden();
            $this->assertGuest();
        }
    }

    public function test_admin_can_open_read_only_log_viewer(): void
    {
        $this->seed(AdminRoleSeeder::class);

        $admin = User::factory()->create();
        $admin->assignRole('super_admin');

        File::ensureDirectoryExists(storage_path('logs'));
        File::put(storage_path('logs/admin-test.log'), '[2026-05-03 10:00:00] local.INFO: Admin log viewer test'.PHP_EOL);

        $this->actingAs($admin);

        $this->get('/log-viewer')
            ->assertOk()
            ->assertSee('Log Viewer');

        $this->getJson('/log-viewer/api/files')
            ->assertOk()
            ->assertJsonFragment([
                'name' => 'admin-test.log',
                'can_download' => false,
                'can_delete' => false,
            ]);
    }

    public function test_regular_user_cannot_open_log_viewer(): void
    {
        $this->actingAs(User::factory()->create());

        $this->get('/log-viewer')
            ->assertForbidden();
    }

    public function test_log_viewer_redacts_sensitive_values(): void
    {
        $this->seed(AdminRoleSeeder::class);

        $admin = User::factory()->create();
        $admin->assignRole('super_admin');

        File::ensureDirectoryExists(storage_path('logs'));
        File::put(
            storage_path('logs/admin-test.log'),
            '[2026-05-03 10:00:00] local.ERROR: Authorization: Bearer secret-token pinfl=12345678901234 "password":"secret"'.PHP_EOL
        );

        $this->actingAs($admin);

        $response = $this->getJson('/admin/api/logs/files/admin-test.log?lines=10')
            ->assertOk()
            ->assertJsonPath('data.lines.0.text', '[2026-05-03 10:00:00] local.ERROR: Authorization: Bearer [REDACTED] pinfl=[REDACTED] "password":"[REDACTED]"');

        $this->assertStringNotContainsString('secret-token', $response->getContent());
        $this->assertStringNotContainsString('12345678901234', $response->getContent());
    }

    private function postFreshDatabase(array $payload)
    {
        return $this->withSession(['_token' => 'fresh-db-test-token'])
            ->withHeader('X-CSRF-TOKEN', 'fresh-db-test-token')
            ->postJson('/admin/api/database/fresh', $payload);
    }
}
