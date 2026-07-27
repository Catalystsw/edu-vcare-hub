---
title: "ADR 0005: Platform scale tier and SLO targets"
owner: platform-team
service: vcare-platform
status: accepted
date: 2026-07-23
last_verified: 2026-07-23
tags: [adr, decision, capacity, nfr, slo, platform]
related: [capacity, nfr-slo, deployment, adr-0004]
---

# ADR 0005 — Platform scale tier and SLO targets

- **Status:** Accepted
- **Date:** 2026-07-23
- **Deciders:** platform-team

## Context
Capacity and resilience work needs a **shared** scale assumption and a **shared** set of SLOs — targets
that span both services (they share one user base and one availability promise). These are
**platform-altitude** ([ADR 0004](./0004-doc-altitude-split.md)); individual services then refine them
(e.g. Identity's login-latency budget is inflated by argon2). This ADR records the platform targets;
the descriptive detail lives in [capacity.md](../architecture/capacity.md) and
[nfr-slo.md](../architecture/nfr-slo.md).

## Decision
Design the platform for the **regional-growth tier** and adopt these SLOs:

| Target | Value |
|---|---|
| Registered users / DAU | ~250k / ~30k |
| Region topology | Single region, multi-AZ (multi-region deferred) |
| Availability (tier-1 services) | 99.9% |
| Latency — standard endpoints | < 200 ms p95 |
| Latency — cryptographic endpoints (login/register) | < 400 ms p95 |
| Cross-service `/internal/*` calls | 2 s timeout + retry/backoff |
| Graceful-degradation window | ≤ access-token TTL (Care validates existing JWTs locally through an Identity blip) |

The **degrade vs must-not-degrade** cross-service failure policy is binding (landscape.md; Care
[ADR 0003](../../vcare-care-api/docs/adr/0003-degrade-vs-must-not-degrade-cross-service.md)).

## Consequences
- ➕ Both services size and set SLOs against one agreed frame; the hub is the single source for the tier.
- ➕ Services refine, not redefine — Identity's NFRs (token TTLs, argon2 latency) cite this ADR rather
  than re-deciding scale.
- ➖ A tier change is a platform decision (new hub ADR), not a unilateral service change.

## Alternatives considered
- **Pilot tier (~10k users):** under-provisions the 12–18-month horizon. Rejected.
- **Large/multi-region tier (~5M):** over-engineers the MVP (partitioning, dedicated worker tiers).
  Recorded as the deferred next tier in [capacity.md](../architecture/capacity.md).
