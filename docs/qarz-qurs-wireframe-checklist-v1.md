# Qarz-Qurs Low-Fi Wireframe Checklist v1 (Locked)

Last updated: 2026-03-04
Canonical Figma file: [Qarz-Qurs iOS - Current UI + MVP Flows](https://www.figma.com/design/CF85InWV23pOtIaHM4EcRF)
Use with:
- `docs/qarz-qurs-business-flows-v1.md`
- `docs/qarz-qurs-ia-page-map-v1.md`
- `docs/figma-screen-inventory.csv`

## Status values
Use one status per item:
- `TODO`
- `IN_PROGRESS`
- `DONE`
- `BLOCKED`

## Global low-fi requirements
### Layout and navigation
- [ ] Safe-area clean on all screens.
- [ ] One clear primary CTA per screen.
- [ ] Back/cancel behavior defined for all sheets/modals.
- [ ] Unsaved form state is preserved or explicitly confirmed.

### Required state coverage
- [ ] `default`
- [ ] `loading`
- [ ] `empty`
- [ ] `error`
- [ ] `modal`
- [ ] `keyboard`
- [ ] `success`
- [ ] `failure`
- [ ] `pending`

### Copy and semantics
- [ ] Use stable action labels: `Finalize`, `Settle`, `Close`, `Cancel`, `Adjust`.
- [ ] Money direction copy is explicit (`You owe` / `You are owed`).
- [ ] Disabled actions always show reason.

### Accessibility baseline
- [ ] 44x44pt min interaction target intent.
- [ ] Dynamic Type layout checked (no clipping/overlap).
- [ ] VoiceOver labels defined for settle/finalize/pay/cancel actions.
- [ ] Non-color status cues are present.

## Core flow checklists
### 1) Onboarding
- [ ] Phone entry + OTP + retry.
- [ ] Session-expired return path.
- [ ] Invite token path to post-auth accept.
- [ ] Success routes into main shell.

### 2) Pair flow
- [ ] Pair timeline includes finance events + contextual comments.
- [ ] Create expense draft -> finalize.
- [ ] Create debt draft -> active.
- [ ] Settle full and settle partial paths.
- [ ] Debt cancel sheet visible only for allowed roles.

### 3) Group flow
- [ ] Group thread + member entry points.
- [ ] Expense/debt creation and finalize paths.
- [ ] Settlement strategy switch (`simplified`, `pairwise`).
- [ ] Ownership-protected controls are annotated.

### 4) Bundle flow
- [ ] Create bundle.
- [ ] Add items.
- [ ] Settle bundle.
- [ ] Close/archive bundle.

### 5) Payment flow
- [ ] Method/channel step includes Apple Pay, redirect, direct, cash-offline.
- [ ] Review step shows allocations and strategy.
- [ ] Processing -> success/failure/pending routes.
- [ ] Pending reconciliation route back to source context.

### 6) Activity/reconciliation/export
- [ ] Immutable timeline representation.
- [ ] Deterministic balance derivation explanation.
- [ ] Export entry points: CSV + PDF.
- [ ] Export success/failure states.

## Policy lock overlays (must be visible in wireframes/prototype notes)
- [ ] Multi-currency with FX lock at payment execution.
- [ ] Finalized obligations immutable; correction via adjustment entry only.
- [ ] Invite accept auto-opens joined context.
- [ ] Active debt cancel requires reason code (+ optional note).
- [ ] Offline cash records require payer/payee + allocation details.

## Prototype lock (must be clickable)
1. Onboarding end-to-end.
2. Pair settlement (full + partial).
3. Group settlement with strategy switch.
4. Bundle lifecycle.
5. Invite accept token flow.
6. Activity + reconciliation + export.

## QA gates before high-fidelity
- [ ] No dead-end prototype links on critical paths.
- [ ] Every failure state has recovery path.
- [ ] State transitions match locked lifecycle rules.
- [ ] Engineering/API contract review sign-off completed.

## Definition of done
- [ ] All 32 screens represented in low-fi with required critical states.
- [ ] Tier-1 prototypes (1-6) complete and testable.
- [ ] Locked policy annotations embedded in prototype notes.
- [ ] Ready for UI system application and high-fidelity pass.

## Flow lock changelog
| Date | Decision | Owners |
|---|---|---|
| 2026-03-04 | Wireframe criteria and prototype QA gates locked for MVP | Product, Design, iOS Engineering, Backend Engineering |
