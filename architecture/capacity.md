---
title: vcare Platform — Capacity & Scale Model
owner: platform-team
service: vcare-platform
status: stable
last_verified: 2026-07-23
tags: [architecture, capacity, scale, platform]
related: [overview, deployment, nfr-slo]
---

# vcare Platform — Capacity & Scale Model

The **platform-altitude** capacity picture: the shared scale tier, how the services' loads differ, and
how shared infrastructure is sized. Each service's own math (e.g. Identity's argon2 budget, Care's
slot-computation load) lives in that service's `docs/architecture/capacity.md` — this page sets the
common frame and links down. Decision record: [ADR 0005](../adr/0005-platform-scale-tier-and-slos.md).

## Platform scale tier
The platform is designed for the **regional-growth** tier (a ~12–18-month target):

| Dimension | Platform target |
|---|---|
| Registered users | ~250,000 |
| Daily active users | ~30,000 |
| Region topology | Single region, multi-AZ (multi-region deferred) |

Both services share this user base; their **request shapes differ**, so they scale on different signals.

## Per-service load profile (how they differ)
| Service | Dominant cost | Scaling signal | Detail |
|---|---|---|---|
| **identity-service** | **argon2** password hashing (CPU + RAM per login/register) | **CPU** | [../vcare-identity-api/docs/architecture/capacity.md](../../vcare-identity-api/docs/architecture/capacity.md) |
| **care-service** | **slot computation** on the hot path + search fan-out (~3k doctors, ~3k bookings/day, ~300 concurrent) | **request / concurrency** | [../vcare-care-api/docs/architecture/capacity.md](../../vcare-care-api/docs/architecture/capacity.md) |

The lesson: **do not size the two services identically.** Identity is CPU-bound on a cryptographic
primitive and low-QPS; Care is request/DB-bound. Autoscaling policy and instance shape follow from that
(see [deployment.md](./deployment.md)).

## Shared infrastructure sizing
Each service owns its **own** Postgres and Redis — there is no shared datastore
([data-ownership.md](./data-ownership.md)). "Shared" here means a **common sizing convention**, not a
shared instance:
- **Postgres:** Multi-AZ primary + at least one read replica per service; read-heavy internal/list
  endpoints go to the replica. Connection budgets are protected with transaction pooling (PgBouncer)
  because both services autoscale their app tier.
- **Redis:** Multi-AZ with failover per service; used for idempotency, rate-limit counters, and
  short-TTL caches. All Redis use must **degrade gracefully** — a Redis outage softens behavior, it does
  not take a service down.

## Growth risks to watch (platform-wide)
- **Identity `refresh_tokens`** grows fast (a row per token rotation) and needs scheduled pruning — the
  platform's clearest unbounded-table risk. Detail in Identity's capacity doc.
- **Care `audit_logs`** is the fastest-growing Care table (one row per clinical read, non-best-effort) →
  partition by `created_at` + retention; **`consultations`** grows ~1M/yr → partition by `starts_at`
  before it grows large (see Care's capacity/operations docs).

## Next tier (~5M users) — deferred
Multi-region, table partitioning, and per-service dedicated worker tiers (e.g. an argon2 auth-worker
pool for Identity) come into play beyond this tier. Not built now; recorded so current choices don't
foreclose them.
