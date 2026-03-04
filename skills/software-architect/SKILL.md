---
name: software-architect
description: Use for deep architecture reviews, refactor sequencing, and scalability/stability hardening in the Qarz-Qurs iOS codebase.
---

# Software Architect Skill

Use this skill when the request is about:
- Large refactors or "what next" roadmap decisions
- Stability, scalability, performance, or maintainability hardening
- Module boundaries and ownership cleanup
- Preventing regressions while evolving the product quickly

## Workflow

1. Run the architecture audit script:
   - `skills/software-architect/scripts/architecture-audit.sh`
2. Identify the highest-risk hotspots from the audit output:
   - oversized files,
   - repeated logic across features,
   - weak boundaries (UI/business/network mixed together),
   - low-test critical paths.
3. Apply the priority matrix:
   - read `references/refactor-priority-matrix.md`
4. Apply guardrails for proposed changes:
   - read `references/qarz-qurs-architecture-rules.md`
5. Align with the active roadmap:
   - read `docs/architecture-refactor-roadmap.md`
6. Produce a phased plan with thin vertical slices:
   - each slice must include code changes + tests + verification.
7. Execute one slice at a time:
   - keep each slice behavior-compatible,
   - run tests,
   - commit with a focused message.

## Required Output Shape

For architecture recommendations, always return:
1. Current-state findings ordered by severity.
2. Concrete next 3-5 refactor slices with file-level scope.
3. Risk controls for each slice (tests, rollout, fallback).
4. Clear "do now / do later" split.

## Local Project Context

- This repository is SwiftUI-heavy and feature-driven.
- `Features/` contains most of the app surface area.
- Money/chat/pay flows are high-risk; guard monetary logic with focused tests.
- Keep behavior parity while extracting shared logic.
- Runtime path: `QarzQursApp` -> `AppState` -> `MainTabView` -> feature views/view models.
- Primary scaling hotspots are currently chat surfaces, financial models, and pay flow orchestration.

## Current Hotspot Targets

Use these targets to decide if a refactor is warranted:

- Any view file over 700 lines is an immediate split candidate.
- Any model file over 500 lines with mixed decode concerns is a split candidate.
- Any pair/group view model pair with duplicated orchestration should be normalized via shared support.
- Any money math logic duplicated across 2+ features should move to shared support and get regression tests.

High-value files at the time this skill was authored:

- `Features/Groups/GroupDetailChatView.swift`
- `Features/Pairs/PairChatView.swift`
- `Models/Financials.swift`
- `Models/MeBalanceModels.swift`
- `Features/Payments/PayFlowView.swift`
