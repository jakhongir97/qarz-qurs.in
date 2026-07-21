<?php

declare(strict_types=1);

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Str;
use Inertia\Inertia;
use Inertia\Response;

final class DashboardController extends Controller
{
    public function __invoke(Request $request): Response|RedirectResponse
    {
        if ($request->query('view') === 'jobs') {
            return redirect()->route('horizon.index');
        }

        $views = ['overview', 'users', 'features', 'legal', 'audit', 'account'];
        $view = in_array($request->query('view'), $views, true)
            ? (string) $request->query('view')
            : 'overview';

        return Inertia::render('AdminDashboard', [
            'currentView' => $view,
            'locale' => app()->getLocale(),
            'locales' => collect(array_keys(config('admin.locales')))
                ->mapWithKeys(fn (string $locale): array => [
                    $locale => __("admin.language.locales.{$locale}"),
                ])
                ->all(),
            'translations' => array_merge(trans('admin.js'), [
                'brand' => trans('admin.brand'),
                'dashboard' => trans('admin.dashboard'),
                'language' => trans('admin.language'),
                'nav' => trans('admin.nav'),
                'filters' => trans('admin.filters'),
                'audit' => trans('admin.audit'),
                'roles' => trans('admin.roles'),
                'statuses' => trans('admin.statuses'),
            ]),
            'urls' => [
                'admin' => route('admin.dashboard'),
                'apiBaseUrl' => Str::beforeLast(route('admin.api.me'), '/me'),
                'horizon' => route('horizon.index'),
                'logViewer' => route('log-viewer.index'),
                'login' => route('admin.login'),
                'logo' => asset('images/admin-logo.svg'),
                'logout' => route('admin.logout'),
            ],
            'can' => [
                'viewJobs' => $request->user()->can('admin.jobs.view'),
                'viewLegalDocuments' => $request->user()->can('admin.legal_documents.view'),
                'updateLegalDocuments' => $request->user()->can('admin.legal_documents.update'),
                'freshDatabase' => $this->canFreshDatabase($request),
            ],
        ]);
    }

    private function canFreshDatabase(Request $request): bool
    {
        return app()->environment((array) config('admin.database_refresh.allowed_environments', []))
            && $request->user()->can('admin.database.fresh');
    }
}
