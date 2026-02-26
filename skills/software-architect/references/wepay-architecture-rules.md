# WePay Architecture Rules

## Layer Boundaries

1. Views
- No direct API calls.
- No currency/ledger business rules unless purely presentational.
- Compose small view components; keep side effects delegated.

2. ViewModels / Coordinators
- Own async orchestration and state transitions.
- Depend on typed collaborators (services/repositories/resolvers).
- Return explicit outcomes instead of ad-hoc bool+string patterns when possible.

3. Models
- Own decoding/encoding and normalization only.
- No UI-specific decisions.

4. Networking
- Endpoints remain strongly typed.
- Response mapping and error mapping are deterministic and tested.

## Size Targets

- View file target: <= 500 lines
- ViewModel target: <= 350 lines
- Model file target: <= 300 lines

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

Prefer deterministic unit tests over broad UI tests for core business paths.

## Refactor Safety

- Preserve behavior first, then simplify internals.
- Ship in small slices with tests and verification after each slice.
- Never mix large feature work and architecture rewrites in one batch.
