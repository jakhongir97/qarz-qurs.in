---
name: software-architect
description: Use for deep architecture reviews, refactor sequencing, and scalability/stability hardening in the WePay iOS codebase.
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
2. Identify the highest-risk hotspots:
   - oversized files,
   - repeated logic across features,
   - weak boundaries (UI/business/network mixed together),
   - low-test critical paths.
3. Apply the priority matrix:
   - read `references/refactor-priority-matrix.md`
4. Apply guardrails for proposed changes:
   - read `references/wepay-architecture-rules.md`
5. Produce a phased plan with thin vertical slices:
   - each slice must include code changes + tests + verification.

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
