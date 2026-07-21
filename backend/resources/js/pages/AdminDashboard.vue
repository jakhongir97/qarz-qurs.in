<script setup>
import { computed, onMounted, reactive, ref } from 'vue';
import { Head } from '@inertiajs/vue3';
import {
    Activity,
    BriefcaseBusiness,
    ChevronDown,
    Database,
    Eye,
    EyeOff,
    FileText,
    Globe2,
    KeyRound,
    LayoutDashboard,
    LogOut,
    ScrollText,
    ShieldCheck,
    SlidersHorizontal,
    UserRound,
    UsersRound,
    TriangleAlert,
    X,
} from 'lucide-vue-next';

const props = defineProps({
    currentView: {
        type: String,
        default: 'overview',
    },
    locale: {
        type: String,
        default: 'en',
    },
    locales: {
        type: Object,
        default: () => ({}),
    },
    translations: {
        type: Object,
        default: () => ({}),
    },
    urls: {
        type: Object,
        default: () => ({}),
    },
    can: {
        type: Object,
        default: () => ({}),
    },
});

const dashboardViews = new Set(['overview', 'users', 'features', 'legal', 'audit', 'account']);
const normalizeView = (view) => (dashboardViews.has(view) ? view : 'overview');

const view = ref(normalizeView(props.currentView));
const notice = reactive({ message: '', tone: 'warn' });
const me = ref(null);
const summary = ref(null);
const users = ref([]);
const selectedUser = ref(null);
const features = ref([]);
const legalDocuments = ref([]);
const legalContexts = ref([]);
const legalForm = reactive({
    title: '',
    version: '',
    acceptance_text: '',
    summary: '',
    body: '',
    activate: false,
});
const legalErrors = ref({});
const legalSaving = ref(false);
const legalStatus = reactive({ message: '', tone: 'success' });
const legalCreateOpen = ref(false);
const auditLogs = ref([]);
const overdueSelectedBucket = ref(null);
const overdueDetails = ref([]);
const overdueDetailsLoading = ref(false);
const overdueDetailsError = ref('');
const userFilters = reactive({ search: '', status: '' });
const passwordForm = reactive({
    current_password: '',
    password: '',
    password_confirmation: '',
});
const passwordVisible = reactive({
    current_password: false,
    password: false,
    password_confirmation: false,
});
const passwordErrors = ref({});
const passwordSaving = ref(false);
const passwordStatus = reactive({ message: '', tone: 'success' });
const actionDialog = reactive({
    open: false,
    title: '',
    message: '',
    reasonLabel: '',
    confirmLabel: '',
    reason: '',
    tone: 'default',
    saving: false,
    run: null,
});
const freshDatabase = reactive({
    open: false,
    confirmation: '',
    saving: false,
    error: '',
});
const userDetailOpen = ref(false);
const selectedUserLoadingId = ref(null);
const userStatusModal = reactive({
    open: false,
    status: null,
    label: '',
    reason: '',
    tone: 'default',
    saving: false,
    error: '',
});

const csrfToken = document.querySelector('meta[name="csrf-token"]')?.getAttribute('content') || '';
const dateTimeLocales = {
    en: 'en-US',
    ru: 'ru-RU',
    uz: 'uz-UZ',
};
const adminApiBaseUrl = computed(() => props.urls.apiBaseUrl || '/admin/api');

function t(key, fallback = key) {
    const value = key.split('.').reduce((carry, part) => {
        if (carry && Object.prototype.hasOwnProperty.call(carry, part)) {
            return carry[part];
        }

        return undefined;
    }, props.translations);

    return typeof value === 'string' ? value : fallback;
}

function tf(key, replacements = {}, fallback = key) {
    return Object.entries(replacements).reduce(
        (value, [name, replacement]) => value.replaceAll(`:${name}`, String(replacement)),
        t(key, fallback),
    );
}

function setNotice(message, tone = 'warn') {
    notice.message = message;
    notice.tone = tone;
}

async function api(path, options = {}) {
    const response = await fetch(`${adminApiBaseUrl.value}${path}`, {
        ...options,
        credentials: 'same-origin',
        headers: {
            Accept: 'application/json',
            'Content-Type': 'application/json',
            'X-CSRF-TOKEN': csrfToken,
            ...(options.headers || {}),
        },
    });

    if (response.status === 401 || response.status === 419) {
        window.location.href = props.urls.login || '/admin/login';
        throw new Error(t('session_expired', 'Admin session expired.'));
    }

    if (!response.ok) {
        const body = await response.json().catch(() => ({}));
        const error = new Error(body.message || tf('request_failed', { status: response.status }, `Request failed with ${response.status}`));
        error.errors = body.errors || {};
        throw error;
    }

    return response.json();
}

function humanize(value) {
    return String(value || '')
        .split('\\')
        .pop()
        .replaceAll('.', ' ')
        .replaceAll('_', ' ')
        .replace(/([a-z])([A-Z])/g, '$1 $2')
        .replace(/\s+/g, ' ')
        .trim();
}

function roleLabel(role) {
    return t(`roles.${role}`, humanize(role));
}

function roleList(roles, fallback = '') {
    const labels = (roles || []).map(roleLabel).filter(Boolean);
    return labels.join(', ') || fallback;
}

function initialsFor(value, fallback = 'Q') {
    const initials = String(value || '')
        .split(/\s+/)
        .filter(Boolean)
        .slice(0, 2)
        .map((part) => part.charAt(0))
        .join('');

    return (initials || fallback).toUpperCase();
}

function auditEventLabel(event) {
    return t(`audit.events.${event}`, humanize(event));
}

function auditDescriptionLabel(description) {
    return t(`audit.descriptions.${description}`, humanize(description));
}

function auditSubjectLabel(subjectType, subjectId) {
    if (!subjectType || !subjectId) return '';

    const shortType = subjectType.split('\\').pop();
    return `${t(`audit.subjects.${shortType}`, humanize(shortType))} #${subjectId}`;
}

function auditCauserLabel(causerId) {
    return causerId ? tf('audit.user_id', { id: causerId }, `User #${causerId}`) : '';
}

function formatDateTime(value, fallback = '') {
    if (!value) return fallback;

    const date = new Date(value);

    if (Number.isNaN(date.getTime())) {
        return String(value);
    }

    return new Intl.DateTimeFormat(dateTimeLocales[props.locale] || props.locale || 'en-US', {
        dateStyle: 'medium',
        timeStyle: 'short',
    }).format(date);
}

function formatDate(value, fallback = '') {
    if (!value) return fallback;

    const date = new Date(`${value}T00:00:00`);

    if (Number.isNaN(date.getTime())) {
        return String(value);
    }

    return new Intl.DateTimeFormat(dateTimeLocales[props.locale] || props.locale || 'en-US', {
        dateStyle: 'medium',
    }).format(date);
}

const title = computed(() => t(`views.${view.value}`, view.value.charAt(0).toUpperCase() + view.value.slice(1)));

const adminIdentity = computed(() => {
    if (!me.value) return t('dashboard.loading_session', 'Loading admin session');

    const fallbackUser = tf('user_fallback', { id: me.value.id }, `User #${me.value.id}`);

    return `${me.value.full_name || me.value.phone || fallbackUser} · ${roleList(me.value.roles, t('role_fallback', 'admin'))}`;
});

const accountName = computed(() => {
    if (!me.value) return t('dashboard.loading_session', 'Loading admin session');

    return me.value.full_name || me.value.phone || tf('user_fallback', { id: me.value.id }, `User #${me.value.id}`);
});

const accountSubtitle = computed(() => {
    if (!me.value) return t('role_fallback', 'admin');

    return roleList(me.value.roles, t('role_fallback', 'admin'));
});

const accountMeta = computed(() => {
    if (!me.value) return '';

    return me.value.phone || tf('user_fallback', { id: me.value.id }, `User #${me.value.id}`);
});

const accountPermissionCount = computed(() => me.value?.permissions?.length || 0);

const accountInitials = computed(() => {
    return initialsFor(accountName.value);
});

const documentTitle = computed(() => `${title.value} - ${t('dashboard.title', 'Qarz-Qurs Admin')}`);

const selectedUserName = computed(() => {
    if (!selectedUser.value) return '';

    return selectedUser.value.profile.full_name
        || selectedUser.value.profile.phone
        || tf('user_fallback', { id: selectedUser.value.id }, `User #${selectedUser.value.id}`);
});

const selectedUserInitials = computed(() => initialsFor(selectedUserName.value, 'U'));

const selectedUserSubtitle = computed(() => {
    if (!selectedUser.value) return '';

    const status = t(`statuses.user.${selectedUser.value.status.value}`, selectedUser.value.status.label);
    const identification = t(
        `statuses.identification.${selectedUser.value.identification.status.value}`,
        selectedUser.value.identification.status.label,
    );

    return `${status} · ${identification}`;
});

const selectedUserStatusValue = computed(() => (
    selectedUser.value ? Number(selectedUser.value.status.value) : null
));

const userStatusActions = computed(() => [
    { value: 1, label: t('detail.activate', 'Activate'), class: '' },
    { value: 2, label: t('detail.block', 'Block'), class: 'danger' },
    { value: 3, label: t('detail.suspend', 'Suspend'), class: 'secondary' },
]);

const userStatusModalCanSubmit = computed(() => (
    Boolean(selectedUser.value)
    && userStatusModal.status !== null
    && Number(userStatusModal.status) !== selectedUserStatusValue.value
    && userStatusModal.reason.trim().length > 0
    && !userStatusModal.saving
));

const passwordCriteria = computed(() => {
    const password = passwordForm.password;

    return [
        {
            key: 'min_length',
            label: t('account.password_criteria.min_length', 'At least 16 characters'),
            passed: password.length >= 16,
        },
        {
            key: 'letter',
            label: t('account.password_criteria.letter', 'At least one lowercase letter'),
            passed: /[a-z]/.test(password),
        },
        {
            key: 'uppercase',
            label: t('account.password_criteria.uppercase', 'At least one uppercase letter'),
            passed: /[A-Z]/.test(password),
        },
        {
            key: 'number',
            label: t('account.password_criteria.number', 'At least one number'),
            passed: /\d/.test(password),
        },
        {
            key: 'symbol',
            label: t('account.password_criteria.symbol', 'At least one symbol'),
            passed: /[^A-Za-z0-9]/.test(password),
        },
    ];
});

const passwordMeetsCriteria = computed(() => passwordCriteria.value.every((criterion) => criterion.passed));

const passwordConfirmationMatches = computed(() => (
    passwordForm.password_confirmation.length > 0
    && passwordForm.password === passwordForm.password_confirmation
));

const passwordReadyToSubmit = computed(() => (
    passwordForm.current_password.length > 0
    && passwordMeetsCriteria.value
    && passwordConfirmationMatches.value
));

const overviewMetrics = computed(() => {
    if (!summary.value) return [];

    const data = summary.value;
    const overdue = data.obligations.overdue_buckets;

    return [
        {
            label: t('metrics.users', 'Users'),
            value: data.users.total,
            hint: tf('metrics.active_count', { count: data.users.by_status['1'] || 0 }, `${data.users.by_status['1'] || 0} active`),
        },
        {
            label: t('metrics.verified_users', 'Verified users'),
            value: data.users.by_identification_status['2'] || 0,
            hint: tf('metrics.unverified_count', { count: data.users.by_identification_status['1'] || 0 }, `${data.users.by_identification_status['1'] || 0} unverified`),
        },
        {
            label: t('metrics.open_obligations', 'Open obligations'),
            value: data.obligations.open,
            hint: tf('metrics.over_90_days', { count: overdue['90_plus'] }, `${overdue['90_plus']} over 90 days`),
        },
        {
            label: t('metrics.pending_cash', 'Pending cash'),
            value: data.cash_payments.pending,
            hint: tf('metrics.disputed_count', { count: data.cash_payments.disputed }, `${data.cash_payments.disputed} disputed`),
        },
        {
            label: t('metrics.pending_approvals', 'Pending approvals'),
            value: data.approvals.debts_pending + data.approvals.expenses_pending,
            hint: t('metrics.debts_expenses', 'debts and expenses'),
        },
        {
            label: t('metrics.borrow_stuck_watch', 'Borrow stuck watch'),
            value: data.borrow_requests.disbursement_in_progress,
            hint: tf('metrics.disputed_count', { count: data.borrow_requests.disputed }, `${data.borrow_requests.disputed} disputed`),
        },
        {
            label: t('metrics.consolidations', 'Consolidations'),
            value: data.consolidations.pending,
            hint: t('metrics.pending_review', 'pending review'),
        },
        {
            label: t('metrics.failed_jobs', 'Failed jobs'),
            value: data.system.failed_jobs,
            hint: tf('metrics.ready_jobs_count', { count: data.system.ready_jobs || 0 }, `${data.system.ready_jobs || 0} ready`),
        },
    ];
});

const overdueRows = computed(() => {
    const buckets = summary.value?.obligations?.overdue_buckets || {};

    return [
        {
            key: '1_30',
            label: t('overdue.bucket_0_30', '0-30 days'),
            description: t('overdue.bucket_0_30_description', 'Recently overdue'),
            count: buckets['1_30'] || 0,
            tone: 'low',
        },
        {
            key: '31_60',
            label: t('overdue.bucket_30_60', '30-60 days'),
            description: t('overdue.bucket_30_60_description', 'Needs follow-up'),
            count: buckets['31_60'] || 0,
            tone: 'medium',
        },
        {
            key: '61_90',
            label: t('overdue.bucket_60_90', '60-90 days'),
            description: t('overdue.bucket_60_90_description', 'High risk'),
            count: buckets['61_90'] || 0,
            tone: 'high',
        },
        {
            key: '90_plus',
            label: t('overdue.bucket_90_plus', '90+ days'),
            description: t('overdue.bucket_90_plus_description', 'Legal review candidate'),
            count: buckets['90_plus'] || 0,
            tone: 'critical',
        },
    ];
});

const totalOverdueObligations = computed(() => overdueRows.value.reduce((total, row) => total + row.count, 0));

const selectedOverdueRow = computed(() => overdueRows.value.find((row) => row.key === overdueSelectedBucket.value) || null);

const freshDatabaseConfirmation = computed(() => t('database.confirmation_phrase', 'FRESH DATABASE'));

const freshDatabaseCanSubmit = computed(() => (
    props.can.freshDatabase
    && freshDatabase.confirmation === freshDatabaseConfirmation.value
    && !freshDatabase.saving
));

const localeEntries = computed(() => Object.entries(props.locales));

function localeHref(locale) {
    const url = new URL(props.urls.admin || '/admin', window.location.origin);
    url.searchParams.set('view', view.value);
    url.searchParams.set('locale', locale);

    return url.toString();
}

function switchLocale(locale) {
    if (!locale || locale === props.locale) return;

    window.location.href = localeHref(locale);
}

function openAccountView(event) {
    event.currentTarget.closest('details')?.removeAttribute('open');
    switchView('account');
}

function openActionDialog(config) {
    actionDialog.open = true;
    actionDialog.title = config.title;
    actionDialog.message = config.message || '';
    actionDialog.reasonLabel = config.reasonLabel || t('actions.reason', 'Reason');
    actionDialog.confirmLabel = config.confirmLabel || t('actions.confirm', 'Confirm');
    actionDialog.reason = '';
    actionDialog.tone = config.tone || 'default';
    actionDialog.saving = false;
    actionDialog.run = config.run;
}

function closeActionDialog(force = false) {
    if (actionDialog.saving && !force) return;

    actionDialog.open = false;
    actionDialog.run = null;
    actionDialog.reason = '';
    actionDialog.saving = false;
}

async function confirmActionDialog() {
    if (typeof actionDialog.run !== 'function') return;

    actionDialog.saving = true;

    try {
        await actionDialog.run(actionDialog.reason);
        closeActionDialog(true);
    } catch (error) {
        setNotice(error.message || t('unable_load', 'Unable to load admin data.'));
        actionDialog.saving = false;
    }
}

function openFreshDatabaseModal() {
    if (!props.can.freshDatabase) return;

    freshDatabase.open = true;
    freshDatabase.confirmation = '';
    freshDatabase.saving = false;
    freshDatabase.error = '';
}

function closeFreshDatabaseModal(force = false) {
    if (freshDatabase.saving && !force) return;

    freshDatabase.open = false;
    freshDatabase.confirmation = '';
    freshDatabase.saving = false;
    freshDatabase.error = '';
}

async function confirmFreshDatabase() {
    if (!freshDatabaseCanSubmit.value) return;

    freshDatabase.saving = true;
    freshDatabase.error = '';

    try {
        const result = await api('/database/fresh', {
            method: 'POST',
            body: JSON.stringify({ confirmation: freshDatabase.confirmation }),
        });

        closeFreshDatabaseModal(true);
        setNotice(result.message || t('database.success', 'Database refreshed. Please sign in again.'), 'success');
        window.setTimeout(() => {
            window.location.href = props.urls.login || '/admin/login';
        }, 1200);
    } catch (error) {
        freshDatabase.error = error.message || t('database.failed', 'Database refresh failed.');
        freshDatabase.saving = false;
    }
}

function syncViewUrl(nextView) {
    const url = new URL(window.location.href);
    url.searchParams.set('view', nextView);
    if (!url.searchParams.has('locale') && props.locale) {
        url.searchParams.set('locale', props.locale);
    }
    window.history.replaceState({ view: nextView }, '', url);
}

async function loadMe() {
    const { data } = await api('/me');
    me.value = data;
}

async function loadOverview() {
    const { data } = await api('/dashboard/summary');
    summary.value = data;
}

async function selectOverdueBucket(row) {
    overdueSelectedBucket.value = row.key;
    overdueDetailsLoading.value = true;
    overdueDetailsError.value = '';
    overdueDetails.value = [];

    try {
        const result = await api(`/overdue-obligations?bucket=${encodeURIComponent(row.key)}`);
        overdueDetails.value = result.data || [];
    } catch (error) {
        overdueDetailsError.value = error.message || t('unable_load', 'Unable to load admin data.');
    } finally {
        overdueDetailsLoading.value = false;
    }
}

async function loadUsers() {
    const params = new URLSearchParams();
    const search = userFilters.search.trim();

    if (search) params.set('search', search);
    if (userFilters.status) params.set('status', userFilters.status);

    const result = await api(`/users?${params.toString()}`);
    users.value = result.data;
}

async function loadUserDetail(userId) {
    const { data } = await api(`/users/${userId}`);
    selectedUser.value = data;
}

async function openUserDetail(userId) {
    selectedUserLoadingId.value = userId;

    try {
        await loadUserDetail(userId);
        closeUserStatusModal(false, true);
        userDetailOpen.value = true;
    } catch (error) {
        setNotice(error.message || t('unable_load', 'Unable to load admin data.'));
    } finally {
        selectedUserLoadingId.value = null;
    }
}

function closeUserDetail() {
    userDetailOpen.value = false;
    closeUserStatusModal(false, true);
}

async function loadFeatures() {
    const { data } = await api('/feature-flags');
    features.value = data;
}

async function loadLegalDocuments() {
    const { data } = await api('/legal-documents');
    legalDocuments.value = data.documents || [];
    legalContexts.value = data.contexts || [];
}

function resetLegalForm() {
    legalForm.title = '';
    legalForm.version = '';
    legalForm.acceptance_text = '';
    legalForm.summary = '';
    legalForm.body = '';
    legalForm.activate = false;
    legalErrors.value = {};
}

function openLegalCreateModal() {
    resetLegalForm();
    legalStatus.message = '';
    legalStatus.tone = 'success';
    legalCreateOpen.value = true;
}

function closeLegalCreateModal(force = false) {
    if (legalSaving.value && !force) return;

    legalCreateOpen.value = false;
    resetLegalForm();
    legalStatus.message = '';
}

function legalFieldError(field) {
    const messages = legalErrors.value[field];

    return Array.isArray(messages) && messages.length > 0 ? messages[0] : '';
}

async function createLegalDocument() {
    if (legalSaving.value) return;

    legalSaving.value = true;
    legalErrors.value = {};
    legalStatus.message = '';

    try {
        await api('/legal-documents', {
            method: 'POST',
            body: JSON.stringify(legalForm),
        });

        resetLegalForm();
        await loadLegalDocuments();
        closeLegalCreateModal(true);
        setNotice(t('legal.created', 'Terms created.'), 'success');
    } catch (error) {
        legalErrors.value = error.errors || {};
        legalStatus.tone = 'warn';
        legalStatus.message = error.message || t('legal.create_failed', 'Terms could not be created.');
    } finally {
        legalSaving.value = false;
    }
}

function activateLegalDocument(document) {
    if (document.is_active) return;

    openActionDialog({
        title: t('legal.activate', 'Activate'),
        message: legalDocumentTitle(document),
        confirmLabel: t('legal.activate', 'Activate'),
        tone: 'default',
        run: async () => {
            await api(`/legal-documents/${document.id}/activate`, { method: 'PUT' });
            await loadLegalDocuments();
        },
    });
}

function deactivateLegalDocument(document) {
    if (!document.is_active) return;

    openActionDialog({
        title: t('legal.deactivate', 'Deactivate'),
        message: t('legal.deactivate_message', 'Another available terms document will become active automatically.'),
        confirmLabel: t('legal.deactivate', 'Deactivate'),
        tone: 'warn',
        run: async () => {
            await api(`/legal-documents/${document.id}/deactivate`, { method: 'PUT' });
            await loadLegalDocuments();
        },
    });
}

function updateFeature(flag) {
    const enabled = !flag.enabled;

    openActionDialog({
        title: enabled ? t('features.enable', 'Enable') : t('features.disable', 'Disable'),
        message: flag.name,
        reasonLabel: t('features.reason', 'Reason for feature change'),
        confirmLabel: enabled ? t('features.enable', 'Enable') : t('features.disable', 'Disable'),
        tone: enabled ? 'default' : 'warn',
        run: async (reason) => {
            await api(`/feature-flags/${flag.key}`, {
                method: 'PUT',
                body: JSON.stringify({ enabled, reason }),
            });

            await Promise.all([loadFeatures(), loadOverview()]);
        },
    });
}

function openUserStatusModal(action) {
    if (!selectedUser.value || Number(action.value) === selectedUserStatusValue.value) return;

    userDetailOpen.value = false;
    userStatusModal.open = true;
    userStatusModal.status = Number(action.value);
    userStatusModal.label = action.label;
    userStatusModal.reason = '';
    userStatusModal.tone = Number(action.value) === 2 ? 'danger' : 'default';
    userStatusModal.saving = false;
    userStatusModal.error = '';
}

function closeUserStatusModal(showUserDetail = true, force = false) {
    if (userStatusModal.saving && !force) return;

    userStatusModal.open = false;
    userStatusModal.status = null;
    userStatusModal.label = '';
    userStatusModal.reason = '';
    userStatusModal.tone = 'default';
    userStatusModal.saving = false;
    userStatusModal.error = '';

    if (showUserDetail && selectedUser.value) {
        userDetailOpen.value = true;
    }
}

async function confirmUserStatusModal() {
    if (!userStatusModalCanSubmit.value || !selectedUser.value) return;

    userStatusModal.saving = true;
    userStatusModal.error = '';

    try {
        await api(`/users/${selectedUser.value.id}/status`, {
            method: 'PUT',
            body: JSON.stringify({
                status: Number(userStatusModal.status),
                reason: userStatusModal.reason,
            }),
        });

        await Promise.all([loadUserDetail(selectedUser.value.id), loadUsers()]);
        closeUserStatusModal(true, true);
    } catch (error) {
        userStatusModal.error = error.message || t('unable_load', 'Unable to load admin data.');
        userStatusModal.saving = false;
    }
}

async function loadAudit() {
    const result = await api('/audit-logs');
    auditLogs.value = result.data;
}

function passwordFieldError(field) {
    const messages = passwordErrors.value[field];

    return Array.isArray(messages) && messages.length > 0 ? messages[0] : '';
}

const passwordConfirmationHint = computed(() => {
    if (passwordFieldError('password_confirmation')) return passwordFieldError('password_confirmation');
    if (passwordForm.password_confirmation.length === 0) return '';

    return passwordConfirmationMatches.value
        ? t('account.password_match', 'Passwords match.')
        : t('account.password_mismatch', 'Passwords do not match.');
});

function passwordInputType(field) {
    return passwordVisible[field] ? 'text' : 'password';
}

function togglePasswordVisibility(field) {
    passwordVisible[field] = !passwordVisible[field];
}

function passwordToggleLabel(field) {
    return passwordVisible[field]
        ? t('account.hide_password', 'Hide password')
        : t('account.show_password', 'Show password');
}

function resetPasswordForm() {
    passwordForm.current_password = '';
    passwordForm.password = '';
    passwordForm.password_confirmation = '';
    passwordErrors.value = {};
}

async function updateAccountPassword() {
    passwordSaving.value = true;
    passwordErrors.value = {};
    passwordStatus.message = '';

    try {
        const result = await api('/account/password', {
            method: 'PUT',
            body: JSON.stringify(passwordForm),
        });

        resetPasswordForm();
        passwordStatus.tone = 'success';
        passwordStatus.message = result.message || t('account.password_updated', 'Password updated.');
    } catch (error) {
        passwordErrors.value = error.errors || {};
        passwordStatus.tone = 'warn';
        passwordStatus.message = error.message || t('account.password_update_failed', 'Password could not be updated.');
    } finally {
        passwordSaving.value = false;
    }
}

async function loadCurrentView() {
    try {
        setNotice('');
        await loadMe();

        if (view.value === 'overview') await loadOverview();
        if (view.value === 'users') await loadUsers();
        if (view.value === 'features') await loadFeatures();
        if (view.value === 'legal') await loadLegalDocuments();
        if (view.value === 'audit') await loadAudit();
    } catch (error) {
        setNotice(error.message || t('unable_load', 'Unable to load admin data.'));
    }
}

function switchView(nextView, syncUrl = true) {
    view.value = normalizeView(nextView);
    if (syncUrl) syncViewUrl(view.value);
    loadCurrentView();
}

function moneyMap(value) {
    const entries = Object.entries(value || {});

    if (entries.length === 0) {
        return t('detail.none', 'None');
    }

    return entries.map(([currency, amount]) => `${currency} ${amount}`).join(', ');
}

function balanceTotalLabel(total) {
    const balanceType = total.balance_type?.label || humanize(total.balance_type?.value);

    return `${total.currency_code} · ${balanceType}: ${total.amount_minor}`;
}

function verificationDateLabel(verification) {
    return formatDateTime(verification.completed_at || verification.created_at, t('detail.none', 'None'));
}

function overdueAmountLabel(row) {
    return `${row.remaining_amount} ${row.currency_code}`;
}

function overdueSourceLabel(row) {
    const sourceType = t(`source_types.${row.source_type.key}`, row.source_type.label);
    const period = row.source_period ? ` · ${row.source_period}` : '';

    return `${sourceType} #${row.source_id}${period}`;
}

function legalContextLabel(context) {
    return t(`legal.contexts.${context}`, humanize(context));
}

function legalRequiredContextsLabel(document) {
    const contexts = document.required_contexts || [];

    if (contexts.length === 0) {
        return t('legal.not_required', 'Not required');
    }

    return contexts.map(legalContextLabel).join(', ');
}

function canDeactivateLegalDocument(document) {
    if (!document.is_active) return false;

    return legalDocuments.value.some((candidate) => {
        if (candidate.id === document.id) return false;

        return candidate.current_version || (candidate.versions || []).length > 0;
    });
}

function legalDocumentTitle(document) {
    return t(`legal.documents.${document.code}.title`, document.title);
}

function legalDocumentDescription(document) {
    return t(
        `legal.documents.${document.code}.description`,
        document.description || t('legal.document_fallback_description', 'Terms document for required user consent.'),
    );
}

onMounted(() => {
    switchView(view.value, false);
});
</script>

<template>
    <Head :title="documentTitle" />

    <div class="admin-shell">
        <aside class="sidebar">
            <div class="brand">
                <span class="brand-mark" aria-hidden="true">
                    <img :src="props.urls.logo || '/images/admin-logo.svg'" alt="" />
                </span>
                <div>
                    <strong>Qarz-Qurs</strong>
                    <span>{{ t('brand.section', 'Admin') }}</span>
                </div>
            </div>

            <nav class="nav" :aria-label="t('dashboard.sections_label', 'Admin sections')">
                <button type="button" :class="{ active: view === 'overview' }" @click="switchView('overview')">
                    <LayoutDashboard :size="17" aria-hidden="true" />
                    <span>{{ t('nav.overview', 'Overview') }}</span>
                </button>
                <button type="button" :class="{ active: view === 'users' }" @click="switchView('users')">
                    <UsersRound :size="17" aria-hidden="true" />
                    <span>{{ t('nav.users', 'Users') }}</span>
                </button>
                <button type="button" :class="{ active: view === 'features' }" @click="switchView('features')">
                    <SlidersHorizontal :size="17" aria-hidden="true" />
                    <span>{{ t('nav.features', 'Features') }}</span>
                </button>
                <button v-if="props.can.viewLegalDocuments" type="button" :class="{ active: view === 'legal' }" @click="switchView('legal')">
                    <FileText :size="17" aria-hidden="true" />
                    <span>{{ t('nav.legal', 'Terms') }}</span>
                </button>
                <button type="button" :class="{ active: view === 'audit' }" @click="switchView('audit')">
                    <ScrollText :size="17" aria-hidden="true" />
                    <span>{{ t('nav.audit', 'Audit') }}</span>
                </button>
                <a v-if="props.can.viewJobs" :href="props.urls.horizon" class="nav-link" target="_blank" rel="noopener">
                    <BriefcaseBusiness :size="17" aria-hidden="true" />
                    <span>{{ t('nav.jobs', 'Jobs') }}</span>
                </a>
                <a :href="props.urls.logViewer" class="nav-link">
                    <Activity :size="17" aria-hidden="true" />
                    <span>{{ t('nav.logs', 'Logs') }}</span>
                </a>
            </nav>
        </aside>

        <main class="main">
            <header class="topbar">
                <div>
                    <h1 id="view-title">{{ title }}</h1>
                    <p id="admin-identity">{{ adminIdentity }}</p>
                </div>
                <div class="topbar-actions">
                    <div class="header-control-group">
                        <div class="locale-switch" :title="t('language.label', 'Language')">
                            <Globe2 class="locale-icon" :size="16" aria-hidden="true" />
                            <div class="locale-select-wrap">
                                <select
                                    id="admin-locale"
                                    class="locale-select"
                                    :value="props.locale"
                                    :aria-label="t('language.label', 'Language')"
                                    @change="switchLocale($event.target.value)"
                                >
                                    <option
                                        v-for="[locale, label] in localeEntries"
                                        :key="locale"
                                        :value="locale"
                                    >
                                        {{ locale.toUpperCase() }}
                                    </option>
                                </select>
                                <ChevronDown class="locale-select-icon" :size="16" aria-hidden="true" />
                            </div>
                        </div>
                        <details class="account-menu" :class="{ active: view === 'account' }">
                            <summary class="account-trigger" :aria-label="t('account.menu', 'Account settings')">
                                <span class="account-avatar">{{ accountInitials }}</span>
                                <span class="account-trigger-copy">
                                    <strong>{{ accountName }}</strong>
                                    <small>{{ accountSubtitle }}</small>
                                </span>
                                <ChevronDown class="account-trigger-icon" :size="16" aria-hidden="true" />
                            </summary>
                            <div class="account-popover">
                                <div class="account-popover-head">
                                    <span class="account-avatar large">{{ accountInitials }}</span>
                                    <span>
                                        <strong>{{ accountName }}</strong>
                                        <small>{{ accountMeta }}</small>
                                    </span>
                                </div>
                                <button type="button" class="account-menu-action" :class="{ active: view === 'account' }" @click="openAccountView">
                                    <UserRound :size="16" aria-hidden="true" />
                                    <span>{{ t('account.menu', 'Account settings') }}</span>
                                </button>
                                <form method="POST" :action="props.urls.logout" class="token-form account-menu-form">
                                    <input type="hidden" name="_token" :value="csrfToken">
                                    <button type="submit" class="account-menu-action danger">
                                        <LogOut :size="16" aria-hidden="true" />
                                        <span>{{ t('dashboard.logout', 'Logout') }}</span>
                                    </button>
                                </form>
                            </div>
                        </details>
                    </div>
                </div>
            </header>

            <section v-if="notice.message" class="notice" :data-tone="notice.tone">{{ notice.message }}</section>

            <div v-if="actionDialog.open" class="modal-backdrop" role="presentation">
                <form class="action-dialog" :data-tone="actionDialog.tone" role="dialog" aria-modal="true" @submit.prevent="confirmActionDialog">
                    <div class="action-dialog-head">
                        <div>
                            <h2>{{ actionDialog.title }}</h2>
                            <p v-if="actionDialog.message">{{ actionDialog.message }}</p>
                        </div>
                        <button type="button" class="icon-button" :aria-label="t('actions.cancel', 'Cancel')" @click="closeActionDialog">
                            <X :size="18" aria-hidden="true" />
                        </button>
                    </div>

                    <label class="action-dialog-field">
                        {{ actionDialog.reasonLabel }}
                        <textarea
                            v-model="actionDialog.reason"
                            rows="4"
                            :placeholder="t('actions.reason_placeholder', 'Add context for the audit log')"
                        />
                    </label>

                    <div class="action-dialog-actions">
                        <button type="button" class="ghost" :disabled="actionDialog.saving" @click="closeActionDialog">
                            {{ t('actions.cancel', 'Cancel') }}
                        </button>
                        <button type="submit" :class="{ danger: actionDialog.tone === 'danger' }" :disabled="actionDialog.saving">
                            {{ actionDialog.saving ? t('actions.saving', 'Saving') : actionDialog.confirmLabel }}
                        </button>
                    </div>
                </form>
            </div>

            <div v-if="freshDatabase.open" class="modal-backdrop" role="presentation" @click.self="closeFreshDatabaseModal">
                <form class="action-dialog fresh-database-dialog" data-tone="danger" role="dialog" aria-modal="true" @submit.prevent="confirmFreshDatabase">
                    <div class="action-dialog-head">
                        <div>
                            <h2>{{ t('database.modal_title', 'Fresh database') }}</h2>
                            <p>{{ t('database.modal_subtitle', 'This action is available only in local and dev environments.') }}</p>
                        </div>
                        <button type="button" class="icon-button" :aria-label="t('actions.cancel', 'Cancel')" @click="closeFreshDatabaseModal">
                            <X :size="18" aria-hidden="true" />
                        </button>
                    </div>

                    <div class="danger-confirm-message">
                        <TriangleAlert :size="20" aria-hidden="true" />
                        <p>{{ t('database.warning', 'All tables will be dropped, migrations and seeders will run again, and the current admin session will be lost. Undo is impossible.') }}</p>
                    </div>

                    <label class="action-dialog-field">
                        {{ tf('database.confirm_label', { phrase: freshDatabaseConfirmation }, 'Type FRESH DATABASE to confirm') }}
                        <input
                            v-model="freshDatabase.confirmation"
                            type="text"
                            autocomplete="off"
                            :placeholder="freshDatabaseConfirmation"
                        >
                    </label>

                    <p v-if="freshDatabase.error" class="modal-error-text">{{ freshDatabase.error }}</p>

                    <div class="action-dialog-actions">
                        <button type="button" class="ghost" :disabled="freshDatabase.saving" @click="closeFreshDatabaseModal">
                            {{ t('actions.cancel', 'Cancel') }}
                        </button>
                        <button type="submit" class="danger" :disabled="!freshDatabaseCanSubmit">
                            {{ freshDatabase.saving ? t('database.running', 'Refreshing') : t('database.confirm_button', 'Fresh database') }}
                        </button>
                    </div>
                </form>
            </div>

            <div v-if="legalCreateOpen" class="modal-backdrop" role="presentation" @click.self="closeLegalCreateModal">
                <form class="action-dialog legal-create-dialog" role="dialog" aria-modal="true" @submit.prevent="createLegalDocument">
                    <div class="action-dialog-head">
                        <div>
                            <h2>{{ t('legal.add_terms', 'Add terms') }}</h2>
                            <p>{{ t('legal.add_terms_hint', 'Create a new inactive terms document, or activate it immediately.') }}</p>
                        </div>
                        <button type="button" class="icon-button" :aria-label="t('actions.cancel', 'Cancel')" @click="closeLegalCreateModal">
                            <X :size="18" aria-hidden="true" />
                        </button>
                    </div>

                    <label class="legal-activate-check">
                        <input v-model="legalForm.activate" type="checkbox" />
                        <span>
                            <strong>{{ t('legal.activate_now', 'Activate now') }}</strong>
                            <small>{{ t('legal.activate_now_hint', 'Make this Terms document required for Auth and App immediately.') }}</small>
                        </span>
                    </label>

                    <div class="legal-form-grid">
                        <label>
                            <span>{{ t('legal.fields.title', 'Title') }}</span>
                            <input v-model="legalForm.title" type="text" :placeholder="t('legal.placeholders.title', 'New app terms')" />
                            <small v-if="legalFieldError('title')" class="field-error">{{ legalFieldError('title') }}</small>
                        </label>
                        <label>
                            <span>{{ t('legal.fields.version', 'Version') }}</span>
                            <input v-model="legalForm.version" type="text" :placeholder="t('legal.placeholders.version', '2026-05-04')" />
                            <small v-if="legalFieldError('version')" class="field-error">{{ legalFieldError('version') }}</small>
                        </label>
                        <label class="legal-form-wide">
                            <span>{{ t('legal.fields.acceptance_text', 'Acceptance text') }}</span>
                            <input v-model="legalForm.acceptance_text" type="text" :placeholder="t('legal.placeholders.acceptance_text', 'I read and agree to these terms.')" />
                            <small v-if="legalFieldError('acceptance_text')" class="field-error">{{ legalFieldError('acceptance_text') }}</small>
                        </label>
                        <label class="legal-form-wide">
                            <span>{{ t('legal.fields.summary', 'Summary') }}</span>
                            <textarea v-model="legalForm.summary" rows="3" :placeholder="t('legal.placeholders.summary', 'One summary item per line')"></textarea>
                            <small v-if="legalFieldError('summary')" class="field-error">{{ legalFieldError('summary') }}</small>
                        </label>
                        <label class="legal-form-wide">
                            <span>{{ t('legal.fields.body', 'Body') }}</span>
                            <textarea v-model="legalForm.body" rows="7" :placeholder="t('legal.placeholders.body', 'Paste the full terms body here')"></textarea>
                            <small v-if="legalFieldError('body')" class="field-error">{{ legalFieldError('body') }}</small>
                        </label>
                    </div>

                    <div v-if="legalStatus.message" class="account-status" :data-tone="legalStatus.tone">{{ legalStatus.message }}</div>
                    <div class="action-dialog-actions">
                        <button type="button" class="ghost" :disabled="legalSaving" @click="closeLegalCreateModal">
                            {{ t('actions.cancel', 'Cancel') }}
                        </button>
                        <button type="submit" :disabled="legalSaving">
                            {{ legalSaving ? t('actions.saving', 'Saving') : t('legal.create', 'Create') }}
                        </button>
                    </div>
                </form>
            </div>

            <div v-if="userDetailOpen" class="modal-backdrop" role="presentation" @click.self="closeUserDetail">
                <article class="action-dialog user-dialog" role="dialog" aria-modal="true" aria-labelledby="user-detail-title">
                    <div class="action-dialog-head">
                        <div class="user-dialog-title">
                            <span class="account-avatar large">{{ selectedUserInitials }}</span>
                            <div>
                                <h2 id="user-detail-title">{{ selectedUserName }}</h2>
                                <p>{{ selectedUserSubtitle }}</p>
                            </div>
                        </div>
                        <button type="button" class="icon-button" :aria-label="t('actions.cancel', 'Cancel')" @click="closeUserDetail">
                            <X :size="18" aria-hidden="true" />
                        </button>
                    </div>

                    <div v-if="selectedUser" class="user-dialog-body">
                        <section class="detail-section">
                            <h3>{{ t('detail.profile', 'Profile') }}</h3>
                            <div class="detail-grid account-detail-grid">
                                <div class="detail-row"><span>{{ t('detail.name', 'Name') }}</span><span>{{ selectedUser.profile.full_name }}</span></div>
                                <div class="detail-row"><span>{{ t('detail.phone', 'Phone') }}</span><span>{{ selectedUser.profile.phone }}</span></div>
                                <div class="detail-row"><span>{{ t('detail.pinfl', 'PINFL') }}</span><span>{{ selectedUser.profile.pinfl || t('detail.hidden', 'Hidden') }}</span></div>
                                <div class="detail-row"><span>{{ t('detail.status', 'Status') }}</span><span>{{ t(`statuses.user.${selectedUser.status.value}`, selectedUser.status.label) }}</span></div>
                                <div class="detail-row"><span>{{ t('detail.kyc', 'KYC') }}</span><span>{{ t(`statuses.identification.${selectedUser.identification.status.value}`, selectedUser.identification.status.label) }}</span></div>
                                <div class="detail-row"><span>{{ t('detail.provider', 'Provider') }}</span><span>{{ selectedUser.identification.provider || t('detail.none', 'None') }}</span></div>
                                <div class="detail-row"><span>{{ t('detail.roles', 'Roles') }}</span><span>{{ roleList(selectedUser.roles, t('detail.none', 'None')) }}</span></div>
                                <div class="detail-row"><span>{{ t('detail.created', 'Created') }}</span><span>{{ formatDateTime(selectedUser.created_at) }}</span></div>
                            </div>
                        </section>

                        <section class="detail-section">
                            <h3>{{ t('detail.finance', 'Finance') }}</h3>
                            <div class="detail-grid account-detail-grid">
                                <div class="detail-row"><span>{{ t('detail.open_obligations', 'Open obligations') }}</span><span>{{ selectedUser.financial_summary.open_obligations_count }}</span></div>
                                <div class="detail-row"><span>{{ t('detail.owes', 'Owes') }}</span><span>{{ moneyMap(selectedUser.financial_summary.owes_by_currency) }}</span></div>
                                <div class="detail-row"><span>{{ t('detail.owed', 'Owed') }}</span><span>{{ moneyMap(selectedUser.financial_summary.owed_by_currency) }}</span></div>
                                <div class="detail-row"><span>{{ t('detail.pending_cash_as_payer', 'Pending cash as payer') }}</span><span>{{ selectedUser.financial_summary.pending_cash_as_payer }}</span></div>
                                <div class="detail-row"><span>{{ t('detail.pending_cash_as_receiver', 'Pending cash as receiver') }}</span><span>{{ selectedUser.financial_summary.pending_cash_as_receiver }}</span></div>
                            </div>

                            <div class="mini-list">
                                <strong>{{ t('detail.balances', 'Balances') }}</strong>
                                <span v-if="selectedUser.balance_totals.length === 0">{{ t('empty.balance_totals', 'No balances found.') }}</span>
                                <span v-for="total in selectedUser.balance_totals" :key="`${total.currency_code}-${total.balance_type.value}`">
                                    {{ balanceTotalLabel(total) }}
                                </span>
                            </div>
                        </section>

                        <section class="detail-section">
                            <h3>{{ t('detail.identity', 'Identity') }}</h3>
                            <div class="mini-list">
                                <span v-if="selectedUser.identity_verifications.length === 0">{{ t('empty.identity_verifications', 'No identity checks found.') }}</span>
                                <span v-for="verification in selectedUser.identity_verifications" :key="verification.id">
                                    #{{ verification.id }} · {{ verification.provider || t('detail.none', 'None') }} · {{ verification.status.label }} · {{ verificationDateLabel(verification) }}
                                </span>
                            </div>
                        </section>

                        <section class="detail-section">
                            <h3>{{ t('detail.devices', 'Devices') }}</h3>
                            <div class="mini-list">
                                <span v-if="selectedUser.devices.length === 0">{{ t('empty.devices', 'No devices found.') }}</span>
                                <span v-for="device in selectedUser.devices" :key="device.id">
                                    #{{ device.id }} · {{ device.platform || t('detail.none', 'None') }} · {{ device.app_env || t('detail.none', 'None') }} · {{ formatDateTime(device.last_seen_at, t('detail.never_seen', 'Never seen')) }}
                                </span>
                            </div>
                        </section>

                        <section class="detail-section">
                            <h3>{{ t('detail.legal', 'Legal') }}</h3>
                            <div class="mini-list">
                                <span v-if="selectedUser.legal_acceptances.length === 0">{{ t('empty.legal_acceptances', 'No accepted documents found.') }}</span>
                                <span v-for="acceptance in selectedUser.legal_acceptances" :key="acceptance.id">
                                    {{ acceptance.document_code || t('detail.document', 'Document') }} · v{{ acceptance.version }} · {{ formatDateTime(acceptance.accepted_at, t('detail.none', 'None')) }}
                                </span>
                            </div>
                        </section>

                        <div class="toolbar user-dialog-toolbar">
                            <button
                                v-for="action in userStatusActions"
                                :key="action.value"
                                type="button"
                                :class="action.class"
                                :disabled="selectedUserStatusValue === action.value"
                                @click="openUserStatusModal(action)"
                            >
                                {{ action.label }}
                            </button>
                        </div>
                    </div>
                </article>
            </div>

            <div v-if="userStatusModal.open" class="modal-backdrop" role="presentation" @click.self="closeUserStatusModal()">
                <form class="action-dialog status-action-dialog" :data-tone="userStatusModal.tone" role="dialog" aria-modal="true" @submit.prevent="confirmUserStatusModal">
                    <div class="action-dialog-head">
                        <div>
                            <h2>{{ userStatusModal.label }}</h2>
                            <p>
                                {{ selectedUserName }}
                                <span v-if="selectedUser"> · {{ t(`statuses.user.${selectedUser.status.value}`, selectedUser.status.label) }}</span>
                            </p>
                        </div>
                        <button type="button" class="icon-button" :aria-label="t('actions.cancel', 'Cancel')" @click="closeUserStatusModal()">
                            <X :size="18" aria-hidden="true" />
                        </button>
                    </div>

                    <label class="action-dialog-field">
                        {{ t('detail.status_reason', 'Reason for status change') }}
                        <textarea
                            v-model="userStatusModal.reason"
                            rows="4"
                            :placeholder="t('detail.status_reason_placeholder', 'Explain why this status is changing')"
                            required
                        />
                    </label>

                    <p class="modal-help-text">{{ t('detail.status_action_hint', 'This change will be saved to the audit log.') }}</p>

                    <p v-if="userStatusModal.error" class="modal-error-text">{{ userStatusModal.error }}</p>

                    <div class="action-dialog-actions">
                        <button type="button" class="ghost" :disabled="userStatusModal.saving" @click="closeUserStatusModal()">
                            {{ t('actions.cancel', 'Cancel') }}
                        </button>
                        <button type="submit" :class="{ danger: userStatusModal.tone === 'danger' }" :disabled="!userStatusModalCanSubmit">
                            {{ userStatusModal.saving ? t('actions.saving', 'Saving') : userStatusModal.label }}
                        </button>
                    </div>
                </form>
            </div>

            <section v-show="view === 'overview'" id="view-overview" class="view active">
                <div id="metrics" class="metrics-grid">
                    <article v-for="metric in overviewMetrics" :key="metric.label" class="metric">
                        <span>{{ metric.label }}</span>
                        <strong>{{ metric.value }}</strong>
                        <small>{{ metric.hint }}</small>
                    </article>
                </div>

                <div v-if="summary || props.can.freshDatabase" class="overview-grid">
                    <article v-if="summary" class="dashboard-card overdue-card">
                        <div class="dashboard-card-head">
                            <div>
                                <h2>{{ t('overdue.title', 'Overdue obligations') }}</h2>
                                <p>{{ t('overdue.subtitle', 'Open obligations grouped by days past due.') }}</p>
                            </div>
                            <span class="overdue-total">{{ totalOverdueObligations }}</span>
                        </div>

                        <div class="overdue-table" role="table" :aria-label="t('overdue.title', 'Overdue obligations')">
                            <div class="overdue-table-head" role="row">
                                <span role="columnheader">{{ t('overdue.bucket', 'Bucket') }}</span>
                                <span role="columnheader">{{ t('overdue.count', 'Count') }}</span>
                                <span role="columnheader">{{ t('overdue.action', 'Meaning') }}</span>
                            </div>
                            <button
                                v-for="row in overdueRows"
                                :key="row.key"
                                type="button"
                                class="overdue-row"
                                :class="{ selected: overdueSelectedBucket === row.key }"
                                :aria-pressed="overdueSelectedBucket === row.key"
                                role="row"
                                @click="selectOverdueBucket(row)"
                            >
                                <span role="cell" class="overdue-bucket" :data-tone="row.tone">{{ row.label }}</span>
                                <strong role="cell">{{ row.count }}</strong>
                                <span role="cell">{{ row.description }}</span>
                            </button>
                        </div>

                        <div class="overdue-meta">
                            <span>{{ t('overdue.current', 'Current or not due') }}: {{ summary.obligations.overdue_buckets.current || 0 }}</span>
                            <span>{{ t('overdue.no_due_date', 'No due date') }}: {{ summary.obligations.overdue_buckets.unpaid_no_due_date || 0 }}</span>
                        </div>

                        <div class="overdue-detail-panel">
                            <div class="overdue-detail-head">
                                <div>
                                    <h3>
                                        {{ selectedOverdueRow ? selectedOverdueRow.label : t('overdue.select_period', 'Select a period') }}
                                    </h3>
                                    <p>{{ t('overdue.details_subtitle', 'Debtors, creditors, and debt details for the selected period.') }}</p>
                                </div>
                            </div>

                            <div v-if="overdueDetailsLoading" class="overdue-state">{{ t('overdue.loading', 'Loading overdue obligations...') }}</div>
                            <div v-else-if="overdueDetailsError" class="overdue-state error">{{ overdueDetailsError }}</div>
                            <div v-else-if="!overdueSelectedBucket" class="overdue-state">{{ t('overdue.select_hint', 'Choose one overdue period above to see users and debts.') }}</div>
                            <div v-else-if="overdueDetails.length === 0" class="overdue-state">{{ t('overdue.empty', 'No overdue obligations found for this period.') }}</div>
                            <div v-else class="overdue-detail-table">
                                <div class="overdue-detail-table-head">
                                    <span>{{ t('overdue.debtor', 'Debtor') }}</span>
                                    <span>{{ t('overdue.creditor', 'Creditor') }}</span>
                                    <span>{{ t('overdue.debt', 'Debt') }}</span>
                                    <span>{{ t('overdue.amount', 'Amount') }}</span>
                                    <span>{{ t('overdue.due_date', 'Due date') }}</span>
                                    <span>{{ t('overdue.days_overdue', 'Days') }}</span>
                                </div>
                                <div v-for="item in overdueDetails" :key="item.id" class="overdue-detail-row">
                                    <span>
                                        <strong>{{ item.debtor.name }}</strong>
                                        <small>{{ item.debtor.phone || t('detail.none', 'None') }}</small>
                                    </span>
                                    <span>
                                        <strong>{{ item.creditor.name }}</strong>
                                        <small>{{ item.creditor.phone || t('detail.none', 'None') }}</small>
                                    </span>
                                    <span>
                                        <strong>{{ item.source_title }}</strong>
                                        <small>{{ overdueSourceLabel(item) }}</small>
                                    </span>
                                    <span>
                                        <strong>{{ overdueAmountLabel(item) }}</strong>
                                        <small>{{ t('overdue.original_amount', 'Original') }}: {{ item.amount }} {{ item.currency_code }}</small>
                                    </span>
                                    <span>{{ formatDate(item.due_date) }}</span>
                                    <span>{{ item.days_overdue }}</span>
                                </div>
                            </div>
                        </div>
                    </article>

                    <article v-if="props.can.freshDatabase" class="dashboard-card danger-zone-card">
                        <div class="danger-zone-copy">
                            <span class="danger-zone-icon">
                                <Database :size="20" aria-hidden="true" />
                            </span>
                            <div>
                                <h2>{{ t('database.card_title', 'Developer database') }}</h2>
                                <p>{{ t('database.card_subtitle', 'Local/dev only. Drop all tables, rerun migrations, and seed fresh data.') }}</p>
                            </div>
                        </div>
                        <button type="button" class="danger" @click="openFreshDatabaseModal">
                            {{ t('database.fresh_button', 'Fresh DB') }}
                        </button>
                    </article>
                </div>
            </section>

            <section v-show="view === 'account'" id="view-account" class="view active">
                <div class="account-layout">
                    <article class="account-card account-profile-card">
                        <div class="account-card-heading">
                            <span class="account-card-icon">
                                <UserRound :size="20" aria-hidden="true" />
                            </span>
                            <div>
                                <h2>{{ t('account.profile_title', 'Account') }}</h2>
                                <p>{{ t('account.profile_subtitle', 'Your admin profile and access level.') }}</p>
                            </div>
                        </div>

                        <div class="account-profile-hero">
                            <span class="account-avatar xl">{{ accountInitials }}</span>
                            <div>
                                <strong>{{ accountName }}</strong>
                                <span>{{ accountSubtitle }}</span>
                            </div>
                        </div>

                        <div class="detail-grid account-detail-grid">
                            <div class="detail-row"><span>{{ t('account.fields.name', 'Name') }}</span><span>{{ accountName }}</span></div>
                            <div class="detail-row"><span>{{ t('account.fields.phone', 'Phone') }}</span><span>{{ accountMeta }}</span></div>
                            <div class="detail-row"><span>{{ t('account.fields.role', 'Role') }}</span><span>{{ accountSubtitle }}</span></div>
                            <div class="detail-row"><span>{{ t('account.fields.permissions', 'Permissions') }}</span><span>{{ accountPermissionCount }}</span></div>
                        </div>
                    </article>

                    <article class="account-card">
                        <div class="account-card-heading">
                            <span class="account-card-icon">
                                <ShieldCheck :size="20" aria-hidden="true" />
                            </span>
                            <div>
                                <h2>{{ t('account.password_title', 'Password') }}</h2>
                                <p>{{ t('account.password_subtitle', 'Use a strong password to protect admin access.') }}</p>
                            </div>
                        </div>

                        <form class="account-password-form" @submit.prevent="updateAccountPassword">
                            <label>
                                {{ t('account.fields.current_password', 'Current password') }}
                                <span class="password-input-wrap">
                                    <input
                                        v-model="passwordForm.current_password"
                                        :type="passwordInputType('current_password')"
                                        autocomplete="current-password"
                                        :aria-invalid="passwordFieldError('current_password') ? 'true' : 'false'"
                                        required
                                    >
                                    <button
                                        type="button"
                                        class="password-visibility-button"
                                        :aria-label="passwordToggleLabel('current_password')"
                                        :title="passwordToggleLabel('current_password')"
                                        @click="togglePasswordVisibility('current_password')"
                                    >
                                        <EyeOff v-if="passwordVisible.current_password" :size="18" aria-hidden="true" />
                                        <Eye v-else :size="18" aria-hidden="true" />
                                    </button>
                                </span>
                                <small v-if="passwordFieldError('current_password')" class="field-error">
                                    {{ passwordFieldError('current_password') }}
                                </small>
                            </label>

                            <label>
                                {{ t('account.fields.new_password', 'New password') }}
                                <span class="password-input-wrap">
                                    <input
                                        v-model="passwordForm.password"
                                        :type="passwordInputType('password')"
                                        autocomplete="new-password"
                                        minlength="16"
                                        :aria-invalid="passwordFieldError('password') ? 'true' : 'false'"
                                        required
                                    >
                                    <button
                                        type="button"
                                        class="password-visibility-button"
                                        :aria-label="passwordToggleLabel('password')"
                                        :title="passwordToggleLabel('password')"
                                        @click="togglePasswordVisibility('password')"
                                    >
                                        <EyeOff v-if="passwordVisible.password" :size="18" aria-hidden="true" />
                                        <Eye v-else :size="18" aria-hidden="true" />
                                    </button>
                                </span>
                                <small v-if="passwordFieldError('password')" class="field-error">
                                    {{ passwordFieldError('password') }}
                                </small>
                            </label>

                            <label>
                                {{ t('account.fields.confirm_password', 'Confirm new password') }}
                                <span class="password-input-wrap">
                                    <input
                                        v-model="passwordForm.password_confirmation"
                                        :type="passwordInputType('password_confirmation')"
                                        autocomplete="new-password"
                                        :aria-invalid="passwordFieldError('password_confirmation') || (passwordForm.password_confirmation.length > 0 && !passwordConfirmationMatches) ? 'true' : 'false'"
                                        required
                                    >
                                    <button
                                        type="button"
                                        class="password-visibility-button"
                                        :aria-label="passwordToggleLabel('password_confirmation')"
                                        :title="passwordToggleLabel('password_confirmation')"
                                        @click="togglePasswordVisibility('password_confirmation')"
                                    >
                                        <EyeOff v-if="passwordVisible.password_confirmation" :size="18" aria-hidden="true" />
                                        <Eye v-else :size="18" aria-hidden="true" />
                                    </button>
                                </span>
                                <small
                                    v-if="passwordConfirmationHint"
                                    class="field-hint"
                                    :class="{ success: passwordConfirmationMatches && !passwordFieldError('password_confirmation'), error: !passwordConfirmationMatches || Boolean(passwordFieldError('password_confirmation')) }"
                                >
                                    {{ passwordConfirmationHint }}
                                </small>
                            </label>

                            <div class="password-rules">
                                <div class="password-rules-title">
                                    <KeyRound :size="15" aria-hidden="true" />
                                    {{ t('account.password_rules', 'Password must include:') }}
                                </div>
                                <ul class="password-rule-list">
                                    <li
                                        v-for="criterion in passwordCriteria"
                                        :key="criterion.key"
                                        :class="{ passed: criterion.passed }"
                                    >
                                        <span aria-hidden="true">{{ criterion.passed ? '✓' : '•' }}</span>
                                        {{ criterion.label }}
                                    </li>
                                </ul>
                            </div>

                            <div v-if="passwordStatus.message" class="account-status" :data-tone="passwordStatus.tone">
                                {{ passwordStatus.message }}
                            </div>

                            <div class="account-form-actions">
                                <button type="button" class="ghost" :disabled="passwordSaving" @click="resetPasswordForm">
                                    {{ t('account.reset', 'Reset') }}
                                </button>
                                <button type="submit" :disabled="passwordSaving || !passwordReadyToSubmit">
                                    {{ passwordSaving ? t('account.saving', 'Saving') : t('account.update_password', 'Update password') }}
                                </button>
                            </div>
                        </form>
                    </article>
                </div>
            </section>

            <section v-show="view === 'users'" id="view-users" class="view active">
                <form id="user-search" class="toolbar" @submit.prevent="loadUsers">
                    <input v-model="userFilters.search" type="search" :placeholder="t('filters.search_users', 'Search users')">
                    <select v-model="userFilters.status">
                        <option value="">{{ t('filters.any_status', 'Any status') }}</option>
                        <option value="1">{{ t('statuses.user.1', 'Active') }}</option>
                        <option value="2">{{ t('statuses.user.2', 'Blocked') }}</option>
                        <option value="3">{{ t('statuses.user.3', 'Suspended') }}</option>
                        <option value="4">{{ t('statuses.user.4', 'Deleted') }}</option>
                    </select>
                    <button type="submit">{{ t('filters.search', 'Search') }}</button>
                </form>

                <div id="users-list" class="table-wrap users-table-wrap">
                    <table class="users-table">
                        <thead>
                            <tr>
                                <th>{{ t('tables.id', 'ID') }}</th>
                                <th>{{ t('tables.name', 'Name') }}</th>
                                <th>{{ t('tables.phone', 'Phone') }}</th>
                                <th>{{ t('tables.status', 'Status') }}</th>
                                <th>{{ t('tables.kyc', 'KYC') }}</th>
                                <th>{{ t('tables.roles', 'Roles') }}</th>
                                <th></th>
                            </tr>
                        </thead>
                        <tbody>
                            <tr v-for="user in users" :key="user.id">
                                <td :data-label="t('tables.id', 'ID')">{{ user.id }}</td>
                                <td :data-label="t('tables.name', 'Name')">{{ user.full_name }}</td>
                                <td :data-label="t('tables.phone', 'Phone')">{{ user.phone }}</td>
                                <td :data-label="t('tables.status', 'Status')">
                                    <span class="status">{{ t(`statuses.user.${user.status.value}`, user.status.label) }}</span>
                                </td>
                                <td :data-label="t('tables.kyc', 'KYC')">
                                    {{ t(`statuses.identification.${user.identification_status.value}`, user.identification_status.label) }}
                                </td>
                                <td :data-label="t('tables.roles', 'Roles')">{{ roleList(user.roles) }}</td>
                                <td class="row-action-cell">
                                    <button
                                        type="button"
                                        class="icon-table-button"
                                        :aria-label="t('tables.open', 'Open')"
                                        :disabled="selectedUserLoadingId === user.id"
                                        :title="t('tables.open', 'Open')"
                                        @click="openUserDetail(user.id)"
                                    >
                                        <Eye :size="16" aria-hidden="true" />
                                    </button>
                                </td>
                            </tr>
                            <tr v-if="users.length === 0">
                                <td colspan="7" class="empty-cell">{{ t('empty.users', 'No users found.') }}</td>
                            </tr>
                        </tbody>
                    </table>
                </div>
            </section>

            <section v-show="view === 'features'" id="view-features" class="view active">
                <div id="feature-flags" class="table-wrap">
                    <table class="feature-table">
                        <thead>
                            <tr>
                                <th>{{ t('tables.name', 'Name') }}</th>
                                <th>{{ t('tables.description', 'Description') }}</th>
                                <th>{{ t('tables.current', 'Current') }}</th>
                                <th>{{ t('tables.default', 'Default') }}</th>
                                <th></th>
                            </tr>
                        </thead>
                        <tbody>
                            <tr v-for="flag in features" :key="flag.key">
                                <td :data-label="t('tables.name', 'Name')">{{ flag.name }}</td>
                                <td :data-label="t('tables.description', 'Description')">{{ flag.description }}</td>
                                <td :data-label="t('tables.current', 'Current')">
                                    <span class="status" :class="flag.enabled ? 'on' : 'off'">
                                        {{ flag.enabled ? t('features.on', 'On') : t('features.off', 'Off') }}
                                    </span>
                                </td>
                                <td :data-label="t('tables.default', 'Default')">
                                    {{ flag.default_enabled ? t('features.on', 'On') : t('features.off', 'Off') }}
                                </td>
                                <td>
                                    <button type="button" @click="updateFeature(flag)">
                                        {{ flag.enabled ? t('features.disable', 'Disable') : t('features.enable', 'Enable') }}
                                    </button>
                                </td>
                            </tr>
                        </tbody>
                    </table>
                </div>
            </section>

            <section v-show="view === 'legal'" id="view-legal" class="view active">
                <div class="legal-layout">
                    <div v-if="props.can.updateLegalDocuments" class="legal-toolbar">
                        <button type="button" @click="openLegalCreateModal">{{ t('legal.add_terms', 'Add terms') }}</button>
                    </div>

                    <div class="legal-contexts">
                        <article v-for="context in legalContexts" :key="context.name" class="legal-context-card">
                            <span>{{ legalContextLabel(context.name) }}</span>
                            <strong>{{ context.required_documents.length }}</strong>
                            <small>{{ t('legal.required_documents', 'Required documents') }}</small>
                        </article>
                    </div>

                    <article v-for="document in legalDocuments" :key="document.id" class="legal-document-card">
                        <div class="legal-document-head">
                            <div>
                                <h2>{{ legalDocumentTitle(document) }}</h2>
                                <p>{{ legalDocumentDescription(document) }}</p>
                            </div>
                        </div>

                        <div class="legal-version-list">
                            <div class="legal-version-row legal-version-head">
                                <span>{{ t('legal.version', 'Version') }}</span>
                                <span>{{ t('legal.published_at', 'Published') }}</span>
                                <span>{{ t('legal.reacceptance', 'Reacceptance') }}</span>
                                <span>{{ t('legal.acceptances', 'Acceptances') }}</span>
                                <span>{{ t('tables.status', 'Status') }}</span>
                                <span>{{ t('legal.context', 'Context') }}</span>
                                <span>{{ t('tables.action', 'Action') }}</span>
                                <span>{{ t('legal.download_pdf', 'Download PDF') }}</span>
                            </div>
                            <div v-for="version in document.versions" :key="version.id" class="legal-version-row">
                                <span>
                                    <strong>{{ version.version }}</strong>
                                    <small v-if="version.is_current">{{ t('legal.current', 'Current') }}</small>
                                </span>
                                <span>{{ formatDateTime(version.published_at, t('detail.none', 'None')) }}</span>
                                <span>{{ version.requires_reacceptance ? t('features.on', 'On') : t('features.off', 'Off') }}</span>
                                <span>{{ version.acceptance_count }}</span>
                                <span>
                                    <span class="status" :class="document.is_active ? 'on' : 'off'">
                                        {{ document.is_active ? t('legal.active', 'Active') : t('legal.inactive', 'Inactive') }}
                                    </span>
                                </span>
                                <span>
                                    <span class="status on">{{ legalRequiredContextsLabel(document) }}</span>
                                </span>
                                <span class="legal-version-action-cell">
                                    <button v-if="props.can.updateLegalDocuments && !document.is_active" type="button" @click="activateLegalDocument(document)">
                                        {{ t('legal.activate', 'Activate') }}
                                    </button>
                                    <button
                                        v-else-if="props.can.updateLegalDocuments"
                                        type="button"
                                        class="secondary"
                                        :disabled="!canDeactivateLegalDocument(document)"
                                        :title="!canDeactivateLegalDocument(document) ? t('legal.active_terms_required', 'Create or activate another terms document first.') : null"
                                        @click="deactivateLegalDocument(document)"
                                    >
                                        {{ t('legal.deactivate', 'Deactivate') }}
                                    </button>
                                    <span v-else>{{ t('detail.none', 'None') }}</span>
                                </span>
                                <span>
                                    <a class="legal-download-link" :href="version.download_url">
                                        {{ t('legal.download_pdf', 'Download PDF') }}
                                    </a>
                                </span>
                            </div>
                        </div>
                    </article>

                    <div v-if="legalDocuments.length === 0" class="table-wrap">
                        <table>
                            <tbody>
                                <tr>
                                    <td class="empty-cell">{{ t('empty.legal_documents', 'No legal documents found.') }}</td>
                                </tr>
                            </tbody>
                        </table>
                    </div>

                </div>
            </section>

            <section v-show="view === 'audit'" id="view-audit" class="view active">
                <div id="audit-logs" class="table-wrap">
                    <table>
                        <thead>
                            <tr>
                                <th>{{ t('tables.id', 'ID') }}</th>
                                <th>{{ t('tables.event', 'Event') }}</th>
                                <th>{{ t('tables.description', 'Description') }}</th>
                                <th>{{ t('tables.causer', 'Causer') }}</th>
                                <th>{{ t('tables.subject', 'Subject') }}</th>
                                <th>{{ t('tables.at', 'At') }}</th>
                            </tr>
                        </thead>
                        <tbody>
                            <tr v-for="log in auditLogs" :key="log.id">
                                <td :data-label="t('tables.id', 'ID')">{{ log.id }}</td>
                                <td :data-label="t('tables.event', 'Event')">{{ auditEventLabel(log.event) }}</td>
                                <td :data-label="t('tables.description', 'Description')">{{ auditDescriptionLabel(log.description) }}</td>
                                <td :data-label="t('tables.causer', 'Causer')">{{ auditCauserLabel(log.causer_id) }}</td>
                                <td :data-label="t('tables.subject', 'Subject')">{{ auditSubjectLabel(log.subject_type, log.subject_id) }}</td>
                                <td :data-label="t('tables.at', 'At')">{{ formatDateTime(log.created_at) }}</td>
                            </tr>
                            <tr v-if="auditLogs.length === 0">
                                <td colspan="6" class="empty-cell">{{ t('empty.audit', 'No audit logs found.') }}</td>
                            </tr>
                        </tbody>
                    </table>
                </div>
            </section>
        </main>
    </div>
</template>
