---
title: vcare Platform — NFRs & SLO Targets
owner: platform-team
service: vcare-platform
status: stable
last_verified: 2026-07-23
tags: [architecture, nfr, slo, availability, latency, platform]
related: [overview, capacity, deployment, landscape]
---

# vcare Platform — NFRs & SLO Targets

The **platform-altitude** non-functional targets. Service-specific SLOs (e.g. Identity's login-latency
budget, which is inflated by argon2) refine these in each spoke's docs/ADRs; this page is the common
baseline. Decision record: [ADR 0005](../adr/0005-platform-scale-tier-and-slos.md).

## Availability
| Scope | Target | Note |
|---|---|---|
| Platform services (tier 1) | **99.9%** | Multi-AZ, single region. Multi-region deferred. |
| Graceful-degradation window | ≤ access-token TTL | An Identity outage does **not** instantly break the platform: Care keeps validating existing JWTs locally until they expire. Only *new* logins/refresh are blocked. |

## Latency (p95)
| Class | Target | Note |
|---|---|---|
| Standard read/write endpoints | **< 200 ms p95** | The platform "hot write" budget. |
| Cryptographic endpoints (login/register) | **< 400 ms p95** | argon2 verify is 150–300 ms; the standard budget cannot literally bind a hashing endpoint. |
| Cross-service `/internal/*` calls | **2 s timeout + retry/backoff** | Binding for every Care → Identity call (landscape.md). |

## Cross-service failure policy (binding)
The platform's defining resilience rule — same transport, **opposite policies** by product/safety
need (see [landscape.md](./landscape.md) and Care
[ADR 0003](../../vcare-care-api/docs/adr/0003-degrade-vs-must-not-degrade-cross-service.md)):
- **Degrade-tolerant** (e.g. Case 2 profile hydration): a slow/absent dependency yields a reduced view
  (placeholder name), **never a failed booking**.
- **Must-not-degrade** (e.g. Case 3 suspension): retry **until success + alert**; a half-applied safety
  action is unacceptable.

## Retention conventions
- **Auth tokens** (Identity): access ~15 min; refresh ~14 days rotating; revoked/expired `refresh_tokens`
  pruned past a 7-day forensic grace. Detail: Identity capacity/ADR.
- **Clinical data** (Care): retained per clinical/compliance policy — see Care's docs.
- **Audit trails** (e.g. Identity `user_status_events`, Care `audit_logs`): append-only, retained long
  term.

## Security posture (platform-wide)
argon2id password hashing, asymmetric JWT signing with local validation, network-isolated `/internal/*`
accepting only service tokens, never trusting client-supplied `X-User-Id`, deny-by-default RBAC +
server-side ownership, no PII/clinical data in logs. Enforced in each spoke; summarized here so the
platform baseline is stated once.
