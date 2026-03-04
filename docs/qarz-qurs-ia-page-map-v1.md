# Qarz-Qurs Information Architecture and Page Map v1 (Locked)

Last updated: 2026-03-04
Canonical Figma file: [Qarz-Qurs iOS - Current UI + MVP Flows](https://www.figma.com/design/CF85InWV23pOtIaHM4EcRF)

## IA goals
- Make debt/credit state understandable in one glance.
- Keep creation and settlement paths short and deterministic.
- Keep pair and group patterns parallel.
- Preserve auditability from thread -> payment -> activity/export.

## Navigation model (iOS native)
### Tab shell
1. Home
2. Chats
3. Activity
4. Profile

### Navigation behavior
- Navigation stack per tab.
- Contextual creation via `+` and sheet flows.
- `Settle` CTA in context headers.

### Global sheets
- Create Expense
- Create Debt
- Create Bundle
- Payment flow
- Debt cancel reason sheet

## Root routing
```mermaid
flowchart LR
  A["Launch"] --> B{"Session valid?"}
  B -->|"No"| C["OTP onboarding"]
  B -->|"Yes"| D["Main tabs"]
  C --> D
  D --> E["Home"]
  D --> F["Chats"]
  D --> G["Activity"]
  D --> H["Profile"]
```

## Context topology
```mermaid
flowchart LR
  A["Home/Chats"] --> B{"Context type"}
  B -->|"Pair"| C["Pair thread"]
  B -->|"Group"| D["Group thread"]
  D --> E["Bundle screens"]
  C --> P["Settle flow"]
  D --> P
  E --> P
  P --> R["Receipt + activity"]
```

## Screen naming convention
All Figma frames and prototype nodes must use:
- `tab-context-screen-state-theme`

Examples:
- `home-global-overview-default-dark`
- `chats-pair-thread-error-dark`
- `activity-group-export-success-dark`

Inventory ID to frame binding:
- `inventory.id` is prefix key.
- State/theme suffix maps from inventory columns.
- Each inventory row has direct frame name match for traceability.

## Figma file page structure (exact)
1. `00 Cover & Principles`
2. `01 IA + Business Flows`
3. `02 Screen Inventory + States`
4. `03 Low-Fi Wireframes`
5. `04 MVP Prototypes`
6. `05 UI System`
7. `06 Accessibility + QA`

## Screen inventory coverage
Inventory source: `docs/figma-screen-inventory.csv`
- Views discovered from SwiftUI: 32
- State variants per view: 9
- Total inventory rows: 288
- Required states: `default`, `loading`, `empty`, `error`, `modal`, `keyboard`, `success`, `failure`, `pending`

## Prototype coverage lock
1. Onboarding end-to-end.
2. Pair settlement (full and partial).
3. Group settlement with strategy switch.
4. Bundle lifecycle (create -> add -> settle -> close).
5. Invite accept token flow with auto-open context.
6. Activity + reconciliation + export.

Each primary CTA and failure path must route to deterministic next state.

## Permission overlays in IA
- Group owner manages membership/settings.
- Members can create obligations by default.
- Finalized obligations immutable; adjustment entry route only.
- Debt cancel action visible only for creator/owner and requires reason input.

## Flow lock changelog
| Date | Decision | Owners |
|---|---|---|
| 2026-03-04 | IA, screen map, and prototype scope locked for MVP | Product, Design, iOS Engineering, Backend Engineering |
