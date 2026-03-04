# Qarz-Qurs Architecture Rules

## Layer Boundaries

1. Views
- No direct API calls.
- No currency/ledger business rules unless purely presentational.
- Compose small view components; keep side effects delegated.
- Keep view-level helper methods visual only (formatting, local selection state).

2. ViewModels / Coordinators
- Own async orchestration and state transitions.
- Depend on typed collaborators (services/repositories/resolvers).
- Return explicit outcomes instead of ad-hoc bool+string patterns when possible.
- Keep endpoint selection and payload mapping in dedicated helper functions or request builders.

3. Models
- Own decoding/encoding and normalization only.
- No UI-specific decisions.
- If backend shape variants grow, split by bounded context (`Expense`, `Debt`, `Balance`) instead of one mega file.

4. Networking
- Endpoints remain strongly typed.
- Response mapping and error mapping are deterministic and tested.
- Avoid embedding feature-specific control flow in `APIClient`; keep it transport-focused.

5. Shared Support Modules
- Shared modules should be narrow, pure, and deterministic.
- Shared money/chat helpers must accept explicit inputs and return plain values.
- Do not move feature-specific policy into shared support unless used by at least two features.

## Size Targets

- View file target: <= 500 lines
- ViewModel target: <= 350 lines
- Model file target: <= 300 lines
- Support/utility file target: <= 250 lines

If over target, split by bounded context, not by arbitrary utility dumping.

## Shared Logic Policy

- If logic appears in 2+ features and is behaviorally identical, extract it.
- Extract into narrow modules with explicit inputs/outputs.
- Keep feature-specific variations parameterized, not copy-pasted.

## Test Policy

Must-have tests for:
- money math and currency normalization,
- parser/resolver behavior,
- request shape and endpoint routing,
- idempotency and retry semantics.
- realtime refresh planning behavior for group/pair detail flows.

Prefer deterministic unit tests over broad UI tests for core business paths.

## Refactor Safety

- Preserve behavior first, then simplify internals.
- Ship in small slices with tests and verification after each slice.
- Never mix large feature work and architecture rewrites in one batch.
- For each slice, capture:
- changed files,
- expected behavior to remain unchanged,
- explicit tests that prove parity.
