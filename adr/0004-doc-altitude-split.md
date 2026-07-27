---
title: "ADR 0004: Documentation altitude split (platform vs service)"
owner: platform-team
service: vcare-platform
status: accepted
date: 2026-07-23
last_verified: 2026-07-23
tags: [adr, decision, documentation, hub, altitude]
related: [adr-0002, overview, capacity, deployment, nfr-slo]
---

# ADR 0004 — Documentation altitude split (platform vs service)

- **Status:** Accepted
- **Date:** 2026-07-23
- **Deciders:** platform-team
- **Refines:** [ADR 0002](./0002-hub-and-spoke-docs.md) (hub-and-spoke) — this ADR does not reverse it;
  it makes precise **which** architecture docs are "org-level" (hub) versus service-level (spoke).

## Context
ADR 0002 established that per-service docs live in the spoke and the hub aggregates the "org-level
architecture/ADRs/glossary" subset. But "org-level architecture" was never enumerated, so the hub's
`architecture/` only ever contained `landscape.md` + `data-ownership.md`. When a service ran
`/system-design`, genuinely **platform-altitude** docs — capacity model, deployment topology,
architecture overview, NFR/SLO targets — were written **into the service repo** instead of the hub.
Result: no single place to understand how the platform scales or deploys, and platform concerns buried
inside one service.

## Decision
Docs are placed by **altitude**, not by who first wrote them.

**Platform altitude → the hub (`vcare-hub/architecture/`, hub-authored):** anything that spans or
compares services, or that a reader needs to understand the whole system.
- `overview.md` — system-of-systems front door
- `landscape.md` — C4 + cross-service calls / integration cases
- `data-ownership.md` — single-writer map
- `capacity.md` — platform scale tier + shared-infra sizing convention
- `deployment.md` — AWS/ECS/ALB conventions, VPC, network isolation, CI/CD, environments
- `nfr-slo.md` — availability/latency/retention targets + failure policies
- ADRs whose consequences cross services

**Service altitude → the spoke (`<service>/docs/architecture/`):** how **one** service is built.
- its own `overview` (its role/boundaries), `data-model`, `api`, `security`, module-specific shards
- its **service-specific** capacity (e.g. Identity's argon2 budget, its refresh-token growth)
- its **service-specific** operations (its exact ALB/pooling setup, its bottleneck→mitigation table)
- ADRs local to that service

**Read rule:** platform/"big-picture" question → start at hub `INDEX.md`. Service-internal question →
that service's `docs/`. **Write rule:** if the doc describes the platform or is needed to reason across
services → hub; if it only concerns one service's internals → that service, with an **up-link** to the
hub for platform context. **No duplication** — the lower-altitude doc links up, it does not copy.

Synced artifacts (service cards, contracts) remain **CI-synced** from spokes per ADR 0002 and are never
hand-edited in the hub. The platform architecture docs above are **hub-authored** (not synced).

## Consequences
- ➕ One place to understand platform scale, deployment, and NFRs; services stay self-contained for
  their own internals.
- ➕ `/system-design` and `/update-docs` now have an unambiguous placement rule (encoded in each spoke's
  CLAUDE.md + commands + the `flow-docs-updater` agent).
- ➖ A `/system-design` pass that touches platform altitude must write in **two** repos (spoke +
  hub) and keep the up-links consistent.
- ➖ Judgement calls remain at the boundary (e.g. a shared convention adopted by one service first);
  resolve by asking "does a second service need this to reason about the system?" — if yes, hub.

## Alternatives considered
- **Thin services (all architecture in the hub):** simplest rule, but the spoke stops being
  self-contained — you must read the hub to know how a service is deployed. Rejected.
- **Everything in the spokes (status quo drift):** no platform view; the original problem. Rejected.
