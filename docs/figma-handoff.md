# Figma Handoff (Current UI Baseline + MVP Flow Lock)

Last updated: 2026-03-04
Primary Figma file: [Qarz-Qurs iOS - Current UI + MVP Flows](https://www.figma.com/design/CF85InWV23pOtIaHM4EcRF)

## Locked deliverables
This handoff combines:
- Exact current iOS UI baseline from simulator captures.
- Editable system foundation (tokens + component targets).
- Product/finance policy lock used by design and engineering.

## Canonical artifacts in repository
### Inventory
- `docs/figma-screen-inventory.csv`
- Total rows: 288 (32 views x 9 required states)
- Required states: `default`, `loading`, `empty`, `error`, `modal`, `keyboard`, `success`, `failure`, `pending`

### Capture package (canonical)
- `output/figma/screenshots/20260304-181840/`
- `output/figma/screenshots/20260304-181840/capture-manifest.csv`
- Manifest status summary:
  - `captured`: 32
  - `skipped`: 256
- Skipped state rows are explicitly marked in inventory notes as intentionally skipped baseline states.

### Design tokens export
- `output/figma/design-tokens.json`
- Generated via `scripts/export_figma_tokens.py`

## Commands used for this lock
```bash
python3 scripts/generate_figma_inventory.py
python3 scripts/ensure_figma_inventory_states.py
python3 scripts/export_figma_tokens.py
python3 scripts/build_canonical_figma_capture.py --timestamp 20260304-181840
```

## Figma page capture sources
- `tmp/figma-ui-board/full-capture-distinct-20260304-162244.html` (full baseline UI board)
- `tmp/figma-pages/00-cover-principles.html`
- `tmp/figma-pages/01-ia-business-flows.html`
- `tmp/figma-pages/02-screen-inventory-states.html`
- `tmp/figma-pages/03-lowfi-wireframes.html`
- `tmp/figma-pages/04-mvp-prototypes.html`
- `tmp/figma-pages/05-ui-system.html`
- `tmp/figma-pages/06-accessibility-qa.html`

Captured nodes confirmed in the current Figma file:
- 00-06 pages: `?node-id=2-2` through `?node-id=8-2`
- Detailed boards:
  - `04 MVP Prototypes - Flow Board`: `?node-id=10-2`
  - `05 UI System - Components Board`: `?node-id=9-2`

Direct node links:
- `00`: https://www.figma.com/design/CF85InWV23pOtIaHM4EcRF?node-id=2-2
- `01`: https://www.figma.com/design/CF85InWV23pOtIaHM4EcRF?node-id=3-2
- `02`: https://www.figma.com/design/CF85InWV23pOtIaHM4EcRF?node-id=4-2
- `03`: https://www.figma.com/design/CF85InWV23pOtIaHM4EcRF?node-id=5-2
- `04`: https://www.figma.com/design/CF85InWV23pOtIaHM4EcRF?node-id=6-2
- `05`: https://www.figma.com/design/CF85InWV23pOtIaHM4EcRF?node-id=7-2
- `06`: https://www.figma.com/design/CF85InWV23pOtIaHM4EcRF?node-id=8-2
- `04-detail`: https://www.figma.com/design/CF85InWV23pOtIaHM4EcRF?node-id=10-2
- `05-detail`: https://www.figma.com/design/CF85InWV23pOtIaHM4EcRF?node-id=9-2

## Figma file page structure (must remain exact)
1. `00 Cover & Principles`
2. `01 IA + Business Flows`
3. `02 Screen Inventory + States`
4. `03 Low-Fi Wireframes`
5. `04 MVP Prototypes`
6. `05 UI System`
7. `06 Accessibility + QA`

## Naming + traceability rules
### Frame naming convention
- `tab-context-screen-state-theme`

### Binding rule
- `docs/figma-screen-inventory.csv::id` is source key.
- Frame prefix must map to inventory ID.
- Suffixes must match state/theme columns.
- Keep bidirectional links in `02 Screen Inventory + States` (inventory row -> frame name and frame name -> inventory row).

## UI system build targets (`05 UI System`)
- Navigation bars, tab bar, sheet headers.
- Buttons (primary/secondary/tertiary/loading/disabled).
- Context cells and transaction cards (expense/debt/payment/bundle).
- Status badges and amount displays with non-color cues.
- Split rows.
- Empty/error/skeleton states.
- Payment cards and receipt blocks.
- Accessibility variants for large Dynamic Type and Reduce Motion-safe behavior.

## Locked policy overlays (must appear in flows and notes)
- Multi-currency with provider FX lock at payment execution.
- Finalized obligations immutable; corrections via adjustment entries.
- Owner-governed group controls.
- Settlement strategy switch: `simplified` and `pairwise`.
- Payment rails: Apple Pay + Redirect + Direct + cash-offline record.
- Timeline model: finance events + contextual comments.
- Invite accept auto-opens joined context.
- Active debt cancellation requires reason and role permission.
- Activity export includes CSV and PDF.

## Prototype lock (`04 MVP Prototypes`)
1. Onboarding end-to-end.
2. Pair settlement full + partial.
3. Group settlement with strategy switch.
4. Bundle lifecycle create -> add -> settle -> close.
5. Invite accept token flow to auto-open context.
6. Activity + reconciliation + export.

All primary CTAs and failure paths must route to deterministic next states.

## API interface lock (engineering alignment)
- `POST /invites/accept` returns `context_type`, `context_id`.
- `POST /pay/preview` and `POST /pay` accept `settlement_strategy`.
- `POST /pay` accepts `payment_channel` including `cash_offline`.
- Debt cancel endpoints:
  - `POST /groups/{groupId}/debts/{debtId}/cancel`
  - `POST /pairs/{pairId}/debts/{debtId}/cancel`
- Export endpoints:
  - `GET /activity/export.csv`
  - `GET /activity/export.pdf`

## Flow lock changelog
| Date | Decision | Owners |
|---|---|---|
| 2026-03-04 | Final MVP policy/flow lock and Figma baseline published | Product, Design, iOS Engineering, Backend Engineering |
