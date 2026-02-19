# WePay / Qarz-Qurs - Full Product Specification for AI Redesign

## 1. Document Purpose
This document defines the current app behavior and system constraints so a redesign can be produced with functional parity.

- Product names in repo: `WePay` (project) and `Qarz-Qurs` (display/branding).
- Scope source: only repository evidence.
- If an item is unknown, it is marked **Not found in repo**.

Primary evidence paths:
- `/Users/jakhongirnematov/Desktop/WePayApp/README.md`
- `/Users/jakhongirnematov/Desktop/WePayApp/project.yml`
- `/Users/jakhongirnematov/Desktop/WePayApp/App/WePayApp.swift`
- `/Users/jakhongirnematov/Desktop/WePayApp/App/AppState.swift`
- `/Users/jakhongirnematov/Desktop/WePayApp/Core/APIClient.swift`
- `/Users/jakhongirnematov/Desktop/WePayApp/Core/APIEndpoints.swift`
- `/Users/jakhongirnematov/Desktop/WePayApp/Core/RealtimeService.swift`
- `/Users/jakhongirnematov/Desktop/WePayApp/Features/**/*`
- `/Users/jakhongirnematov/Desktop/WePayApp/Models/**/*`

---

## 2. Product Definition
### 2.1 What the app is
Qarz-Qurs is a SwiftUI iOS app for shared money management between individuals and groups. It tracks obligations (debt/expense/bundle), shows balances, supports settlement, and syncs with a backend API plus realtime events.

### 2.2 Primary user/persona
- Explicit persona: **Not found in repo**.
- Inferred persona from flows and defaults: users splitting money with friends/groups, with Uzbekistan-oriented onboarding and currency defaults (phone +998 and UZS-first handling).

### 2.3 Platform and runtime
- iOS app target.
- Deployment target: iOS 17.0.
- Xcode project included (`WePay.xcodeproj`).

Evidence:
- `/Users/jakhongirnematov/Desktop/WePayApp/project.yml`
- `/Users/jakhongirnematov/Desktop/WePayApp/README.md`

---

## 3. App Entry and Navigation Specification
### 3.1 App start behavior
1. App boots in `WePayApp` and shows `RootView`.
2. Launch animation overlay appears.
3. Route decision:
- If logged in and onboarding complete -> `MainTabView`.
- Else -> `RequestOTPView` (auth flow).

Evidence:
- `/Users/jakhongirnematov/Desktop/WePayApp/App/WePayApp.swift`
- `/Users/jakhongirnematov/Desktop/WePayApp/Core/LaunchAnimationView.swift`

### 3.2 Main shell
`MainTabView` is the main authenticated shell:
- Base content: `HomeView` in a `NavigationStack`.
- Floating actions on home:
- Chat button opens `ChatsView`.
- AI button opens `VIAssistantView` sheet.

AI sheet status:
- UI exists; backend AI request pipeline is **Not found in repo**.

Evidence:
- `/Users/jakhongirnematov/Desktop/WePayApp/Features/Main/MainTabView.swift`

### 3.3 Information architecture (screen map)
#### Auth and onboarding
- `RequestOTPView`
- Step1 phone
- Step2 OTP verify
- Step3 profile setup
- Step4 contacts sync

#### Main authenticated
- Home dashboard
- Balance list (pay/receive)
- Chats hub
- Pair chat detail
- Group chat detail
- Group profile info
- Add members
- Expense detail
- Debt detail
- Bundle detail + add items
- Activity feed
- Contacts + invites
- Profile + settings
- Payment flow (modal)

Evidence:
- `/Users/jakhongirnematov/Desktop/WePayApp/Features/**/*`

---

## 4. Functional Specification by Module
## 4.1 Authentication and Onboarding
### Flows
1. Enter local phone digits (Uzbek format handling) and request OTP.
2. Verify OTP.
3. Set profile name (or skip).
4. Sync contacts (or skip).

### Behavior requirements
- Token is persisted on successful verification/login.
- Onboarding step progress is persisted and resumable.
- Completing auth requires valid token and user bootstrap.

### Validation
- Phone input max 9 digits (local, app prepends `998`).
- OTP max 6 digits.
- Full name required for update action (skip allowed).

Evidence:
- `/Users/jakhongirnematov/Desktop/WePayApp/Features/Auth/AuthViewModel.swift`
- `/Users/jakhongirnematov/Desktop/WePayApp/Features/Auth/AuthViews.swift`
- `/Users/jakhongirnematov/Desktop/WePayApp/App/AppState.swift`

## 4.2 Home Dashboard
### Display
- Total balance card.
- Receive and pay shortcuts.
- Multi-currency summary strings.
- Quick actions:
- Start chat.
- Create group.
- Open activity.
- Contacts sync reminder card (conditional).

### Data source
- Uses `AppState.currentUser` and `/me` refresh.
- Stats computed in `HomeViewModel`.

Evidence:
- `/Users/jakhongirnematov/Desktop/WePayApp/Features/Home/HomeView.swift`
- `/Users/jakhongirnematov/Desktop/WePayApp/Features/Home/HomeViewModel.swift`

## 4.3 Chats Hub
### Sections
- Direct messages (pairs).
- Group chats.

### Actions
- New direct chat -> Contacts.
- New group chat -> Create group.

### Data behavior
- Loads groups + pairs concurrently.
- Uses cache in corresponding view models.

Evidence:
- `/Users/jakhongirnematov/Desktop/WePayApp/Features/Chats/ChatsView.swift`
- `/Users/jakhongirnematov/Desktop/WePayApp/Features/Groups/GroupsViewModel.swift`
- `/Users/jakhongirnematov/Desktop/WePayApp/Features/Pairs/PairsViewModel.swift`

## 4.4 Pair Chat
### Capabilities
- View pair context summary.
- Create expense/debt from composer menu.
- Open pay flow.
- Parse typed natural-language intent and confirm via draft sheet.
- Finalize drafts and pay targeted obligations from summary actions.

Evidence:
- `/Users/jakhongirnematov/Desktop/WePayApp/Features/Pairs/PairChatView.swift`
- `/Users/jakhongirnematov/Desktop/WePayApp/Features/Chats/ChatIntentParser.swift`
- `/Users/jakhongirnematov/Desktop/WePayApp/Features/Chats/ChatIntentSheet.swift`

## 4.5 Group Chat and Group Management
### Chat capabilities
- Unified feed of expenses, debts, bundles.
- Composer actions for new expense/debt/bundle/pay.
- Chat summary sheets for finalize/pay actions.

### Group actions
- Open group profile.
- Add members.
- Archive group.
- Leave group.

Evidence:
- `/Users/jakhongirnematov/Desktop/WePayApp/Features/Groups/GroupDetailChatView.swift`
- `/Users/jakhongirnematov/Desktop/WePayApp/Features/Groups/GroupDetailView.swift`
- `/Users/jakhongirnematov/Desktop/WePayApp/Features/Groups/AddMembersView.swift`

## 4.6 Expenses
### Create (group)
- Title, amount, currency, split type.
- Participant selection (current user auto-included).
- Custom split supported; custom shares must sum to total.

### Create (pair)
- Title, amount, currency, split type.
- Custom split requires both participants and exact share sum.

### Lifecycle
- Draft -> finalized -> settled -> closed.
- Creator can finalize draft.
- User can pay finalized obligations.
- Creator can close settled expense.

Evidence:
- `/Users/jakhongirnematov/Desktop/WePayApp/Features/Expenses/CreateExpenseView.swift`
- `/Users/jakhongirnematov/Desktop/WePayApp/Features/Pairs/CreatePairExpenseView.swift`
- `/Users/jakhongirnematov/Desktop/WePayApp/Features/Expenses/ExpenseDetailView.swift`
- `/Users/jakhongirnematov/Desktop/WePayApp/Features/Expenses/ExpensesViewModel.swift`

## 4.7 Debts
### Create (group)
- Title, total amount, lenders, mode, split type, currency.
- Equal split and custom split supported.
- Custom lender amounts must sum to total.

### Create (pair)
- Title, amount, mode, currency.

### Lifecycle
- Draft -> active -> settled/cancelled.
- Creator can finalize draft.
- Debtor can pay active obligations.

Evidence:
- `/Users/jakhongirnematov/Desktop/WePayApp/Features/Debts/CreateDebtView.swift`
- `/Users/jakhongirnematov/Desktop/WePayApp/Features/Pairs/CreatePairDebtView.swift`
- `/Users/jakhongirnematov/Desktop/WePayApp/Features/Debts/DebtDetailView.swift`
- `/Users/jakhongirnematov/Desktop/WePayApp/Features/Debts/DebtsViewModel.swift`

## 4.8 Expense Bundles
### Capabilities
- Create bundle draft.
- Add existing expenses to bundle.
- Finalize bundle.
- View bundle obligations.
- Pay finalized bundle via targeted payment.

### Status
- Draft -> finalized -> settled.

Evidence:
- `/Users/jakhongirnematov/Desktop/WePayApp/Features/Bundles/CreateBundleView.swift`
- `/Users/jakhongirnematov/Desktop/WePayApp/Features/Bundles/BundleDetailView.swift`
- `/Users/jakhongirnematov/Desktop/WePayApp/Features/Bundles/BundlesViewModel.swift`

## 4.9 Payments and Settlement
### Modes
- `all`: auto-allocate across outstanding items.
- `target`: allocate to specific debt/expense/bundle.

### Supported channels
- Direct execute.
- Apple Pay intent.
- Local redirect intent.

### Currency options
- Pay currency + source currency selectors.
- Currency list from backend enums and local fallback.

### Additional behaviors
- Preview step returns allocations.
- Execute step uses idempotency key.
- External intent status refresh supported.

Evidence:
- `/Users/jakhongirnematov/Desktop/WePayApp/Features/Payments/PayFlowView.swift`
- `/Users/jakhongirnematov/Desktop/WePayApp/Features/Payments/PayViewModel.swift`
- `/Users/jakhongirnematov/Desktop/WePayApp/Models/Payments.swift`

## 4.10 Contacts and Invites
### Capabilities
- Fetch app contacts.
- Read/normalize device contacts.
- Sync contacts to backend.
- Invite by phone, receive shareable invite link.
- Accept invite by token.
- Start direct pair chat from a contact.

Evidence:
- `/Users/jakhongirnematov/Desktop/WePayApp/Features/Profile/ContactsView.swift`
- `/Users/jakhongirnematov/Desktop/WePayApp/Features/ContactsViewModel.swift`

## 4.11 Activity
### Capabilities
- Aggregates user obligations from pay/receive balances.
- Groups activity by date into sections.
- Shows count summaries and per-item cards.

Evidence:
- `/Users/jakhongirnematov/Desktop/WePayApp/Features/Activity/ActivityView.swift`
- `/Users/jakhongirnematov/Desktop/WePayApp/Features/Activity/ActivityViewModel.swift`

## 4.12 Profile and Settings
### Capabilities
- Edit first/last name.
- Theme selection: system/light/dark.
- Language selection: English/Uzbek.
- Preferred payment currency selection.
- Toggles: push notifications, privacy mode, Face ID.
- Logout.
- Delete account.

Important status:
- Push/FaceID/privacy toggles appear to be local preference toggles only; integration to APNs/biometric enforcement is **Not found in repo**.

Evidence:
- `/Users/jakhongirnematov/Desktop/WePayApp/Features/Profile/ProfileView.swift`
- `/Users/jakhongirnematov/Desktop/WePayApp/Features/Profile/EditNameView.swift`

---

## 5. System and Architecture Specification
## 5.1 Architectural style
- SwiftUI + MVVM.
- View models perform async API requests and publish state via `@Published`.
- Minimal global state via `AppState`.

## 5.2 Core runtime components
- `APIClient`: HTTP request layer, auth header, decode/error handling.
- `APIEndpoints`: centralized routes.
- `TokenManager`: Keychain token persistence with fallback migration.
- `RealtimeService`: websocket (Pusher/Reverb) private-channel updates.
- `LocalizationManager`: runtime language switching.

Evidence:
- `/Users/jakhongirnematov/Desktop/WePayApp/Core/APIClient.swift`
- `/Users/jakhongirnematov/Desktop/WePayApp/Core/APIEndpoints.swift`
- `/Users/jakhongirnematov/Desktop/WePayApp/Core/TokenManager.swift`
- `/Users/jakhongirnematov/Desktop/WePayApp/Core/RealtimeService.swift`
- `/Users/jakhongirnematov/Desktop/WePayApp/Core/LocalizationManager.swift`

## 5.3 Data flow
1. User action in `View`.
2. `ViewModel` validates and composes request.
3. `APIClient` executes via `URLSession`.
4. Response decoded to model structs.
5. `@Published` state updates render new UI.
6. Realtime `scope.updated` events trigger `NotificationCenter` and refresh pair/group detail view models.

Evidence:
- `/Users/jakhongirnematov/Desktop/WePayApp/Features/Groups/GroupDetailViewModel.swift`
- `/Users/jakhongirnematov/Desktop/WePayApp/Features/Pairs/PairDetailViewModel.swift`

## 5.4 Local persistence keys
### Keychain
- Session token under bundle-based service.

### UserDefaults (examples)
- `app_theme`
- `app_language`
- `onboarding_completed`
- `auth_onboarding_step`
- `contacts_sync_*`
- `preferred_pay_currency_code`
- `supported_currency_codes`
- `pref_push_notifications`
- `pref_privacy_mode`
- `pref_face_id`

Evidence:
- `/Users/jakhongirnematov/Desktop/WePayApp/App/AppState.swift`
- `/Users/jakhongirnematov/Desktop/WePayApp/Core/TokenManager.swift`
- `/Users/jakhongirnematov/Desktop/WePayApp/Features/Profile/ProfileView.swift`

---

## 6. API Surface Specification (Repo-derived)
Base URL: `https://qarz-qurs.uz/api`

## 6.1 Auth/user
- `POST /auth/request-otp`
- `POST /auth/verify-otp`
- `POST /logout`
- `GET /me`
- `PUT /me/name`
- `DELETE /me`
- `GET /enums`

## 6.2 Contacts/invites/users
- `GET /users`
- `GET /contacts`
- `POST /contacts/sync`
- `POST /contacts/invite`
- `POST /invites/accept`

## 6.3 Groups
- `GET/POST /groups`
- `GET /groups/{id}`
- `GET/POST /groups/{id}/members`
- `POST /groups/{id}/leave`
- `POST /groups/{id}/archive`

## 6.4 Group expenses/debts/bundles
- `GET/POST /groups/{id}/expenses`
- `GET /groups/{id}/expenses/{expenseId}`
- `POST /groups/{id}/expenses/{expenseId}/finalize`
- `GET /groups/{id}/expenses/{expenseId}/payments`
- `POST /groups/{id}/expenses/{expenseId}/close`

- `GET/POST /groups/{id}/debts`
- `GET /groups/{id}/debts/{debtId}`
- `POST /groups/{id}/debts/{debtId}/finalize`

- `GET/POST /groups/{id}/expense-bundles`
- `GET /groups/{id}/expense-bundles/{bundleId}`
- `POST /groups/{id}/expense-bundles/{bundleId}/finalize`
- `POST /groups/{id}/expense-bundles/{bundleId}/items`
- `GET /groups/{id}/expense-bundles/{bundleId}/obligations`

## 6.5 Pairs
- `GET /pairs`
- `GET /pairs/{id}`
- `POST /pairs/with/{userId}`
- `GET /pairs/{id}/due`

- `GET/POST /pairs/{id}/expenses`
- `GET /pairs/{id}/expenses/{expenseId}`
- `POST /pairs/{id}/expenses/{expenseId}/finalize`
- `GET /pairs/{id}/expenses/{expenseId}/payments`
- `POST /pairs/{id}/expenses/{expenseId}/close`

- `GET/POST /pairs/{id}/debts`
- `GET /pairs/{id}/debts/{debtId}`
- `POST /pairs/{id}/debts/{debtId}/finalize`

## 6.6 Payments
- `POST /groups/{id}/pay/preview`
- `POST /groups/{id}/pay`
- `POST /pairs/{id}/pay/preview`
- `POST /pairs/{id}/pay`
- `POST /pay/preview`
- `POST /pay`
- `POST /payments/intents`
- `GET /payments/intents/{paymentId}`
- `POST /apple-pay/intents`
- `GET /apple-pay/intents/{paymentId}`

## 6.7 System/debug
- `POST /system/db-reset` (explicitly blocked on production in code; debug-only tools)

Evidence:
- `/Users/jakhongirnematov/Desktop/WePayApp/Core/APIEndpoints.swift`
- `/Users/jakhongirnematov/Desktop/WePayApp/Features/**/*ViewModel.swift`

---

## 7. Data Contract Specification (Core domain)
## 7.1 Core entities
- `User`
- `AppGroup`, `GroupMember`
- `Pair`, `PairUser`
- `Expense`, `ExpenseParticipant`
- `Debt`, `DebtParticipant`
- `ExpenseBundle`
- `Obligation`, `ObligationSnapshot`
- `ExpensePayment`
- `PayPreviewResult`, `PayExecutionResult`, `ExternalPaymentIntent`

## 7.2 Enum domain sets
- User status: active/blocked/suspended/deleted.
- Group status: active/archived.
- Group role: owner/admin/member.
- Scope type: group/pair.
- Split type: equal/custom.
- Expense status: draft/finalized/settled/closed.
- Debt status: draft/active/settled/cancelled.
- Obligation status: open/settled/closed.
- Obligation source type: debt/expense/expense bundle.

Evidence:
- `/Users/jakhongirnematov/Desktop/WePayApp/Models/*.swift`

## 7.3 Money encoding rules
- Backend values may arrive as string/int/double and are normalized.
- Internally, most flows use minor units (`Int` cents-like precision).
- Display formatting uses `MoneyCodec` with currency-aware labels.

Evidence:
- `/Users/jakhongirnematov/Desktop/WePayApp/Core/Extensions.swift`
- `/Users/jakhongirnematov/Desktop/WePayApp/Models/User.swift`

---

## 8. UX and Interaction Constraints
## 8.1 Validation constraints
- Amount inputs must parse to positive minor units.
- For custom split flows, shares must be complete and exact-sum.
- For equal split debt in group, amount must divide evenly by lender count.

Evidence:
- `/Users/jakhongirnematov/Desktop/WePayApp/Features/Expenses/ExpensesViewModel.swift`
- `/Users/jakhongirnematov/Desktop/WePayApp/Features/Debts/DebtsViewModel.swift`

## 8.2 Realtime refresh constraints
- Group and pair detail pages subscribe to `RealtimeScopeUpdated` and auto-refresh.
- Realtime channel naming uses user-specific private channels.

Evidence:
- `/Users/jakhongirnematov/Desktop/WePayApp/Core/RealtimeService.swift`
- `/Users/jakhongirnematov/Desktop/WePayApp/Features/Groups/GroupDetailViewModel.swift`
- `/Users/jakhongirnematov/Desktop/WePayApp/Features/Pairs/PairDetailViewModel.swift`

## 8.3 Caching behavior
- Pair and group list view models use static in-memory cache with ~45s TTL.

Evidence:
- `/Users/jakhongirnematov/Desktop/WePayApp/Features/Groups/GroupsViewModel.swift`
- `/Users/jakhongirnematov/Desktop/WePayApp/Features/Pairs/PairsViewModel.swift`

---

## 9. Visual and Design System Constraints
## 9.1 Theme model
- Supports system/light/dark modes.
- Uses `AppColors`, `ChatPalette`, and auth-specific palette tokens.

## 9.2 Existing visual patterns
- Gradient and glass-like cards.
- Rounded corners and material overlays.
- Distinct auth and chat styling systems.

Evidence:
- `/Users/jakhongirnematov/Desktop/WePayApp/Core/DesignSystem.swift`

## 9.3 Localization
- Two localizations: English and Uzbek.
- Runtime language switch via `LocalizationManager`.
- String catalogs are present and symmetric in line count.

Evidence:
- `/Users/jakhongirnematov/Desktop/WePayApp/Core/LocalizationManager.swift`
- `/Users/jakhongirnematov/Desktop/WePayApp/Resources/en.lproj/Localizable.strings`
- `/Users/jakhongirnematov/Desktop/WePayApp/Resources/uz.lproj/Localizable.strings`

---

## 10. Non-functional Requirements (Inferred)
- Must support intermittent network and recover from API failures with user-facing errors.
- Must preserve token/session securely (Keychain first).
- Must stay responsive during async operations (loading indicators exist across flows).
- Must support keyboard-safe and mobile-optimized layouts.

Monitoring, crash reporting, SLA, and performance budgets: **Not found in repo**.

---

## 11. Known Gaps / Not Found in Repo
- Explicit product requirement doc/PRD.
- Explicit target persona document.
- Backend architecture, database schema, server source.
- Push notification integration details.
- Real biometric authentication enforcement implementation.
- Full analytics provider implementation (events exist, provider backend not explicit here).
- Legal/compliance docs (privacy policy, terms, regional compliance).
- Automated tests (`xctest`/unit/UI tests): none detected.
- AI assistant backend integration for `VIAssistantView`.

---

## 12. Redesign Requirements for AI (Functional Parity Contract)
The redesign output must preserve the following behavior:
- OTP onboarding with resumable steps.
- Home balance summary and quick action pathways.
- Pair and group money-conversation model.
- Expense/debt/bundle lifecycle transitions.
- Payment preview and execution with target/all modes.
- Contacts sync/invite/accept invite flows.
- Realtime refresh for group/pair detail contexts.
- Theme and language switching.

Do not remove these without explicit product decision:
- Multi-currency handling.
- Creator-only finalize actions where implemented.
- Exact validation rules for custom/equal splits.
- Settlement/pay flow support for debt/expense/bundle targets.

---

## 13. AI Redesign Deliverables Checklist
Use this as acceptance criteria for redesign outputs.

1. IA and flow map
- Auth flow map.
- Main app navigation map.
- Pair and group lifecycle maps.

2. Screen inventory with states
- Loading, empty, error, success for each major screen.
- Modal/sheet states (pay flow, invite, draft review).

3. Component system
- Reusable tokens for colors, spacing, typography, elevations.
- Reusable card, chip, list row, timeline, composer, and status badge components.

4. Interaction spec
- Precise CTA behavior and disable/enable rules.
- Validation and inline error behavior.
- Keyboard and scroll behavior on mobile.

5. Data binding contract
- View-to-model field mapping for create/edit flows.
- API payload mapping for expense/debt/pay flows.

6. Migration plan
- How redesigned UI maps to existing SwiftUI view models.
- Incremental rollout steps (screen-by-screen).

---

## 14. AI Prompt Starter (for your redesign tool)
Use/adapt this prompt when you feed an AI design/coding system:

"Redesign this iOS app with full functional parity to the attached specification. Keep all money lifecycle rules (draft/finalize/settle/close), payment modes (all/target), contacts/invite flows, localization (EN/UZ), and theme support. Produce:
1) Updated IA,
2) High-fidelity screen specs for every major flow/state,
3) Component library/tokens,
4) Interaction and validation rules,
5) SwiftUI implementation plan mapped to existing view models and API contracts.
Do not invent backend features not defined in spec. Mark unknown items as 'Not found in repo'."

