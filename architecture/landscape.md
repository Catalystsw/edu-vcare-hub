---
title: vcare Platform Landscape (System of Systems)
owner: platform-team
service: vcare-platform
status: stable
last_verified: 2026-07-23
tags: [architecture, landscape, c4, dependencies, integration]
related: [service-catalog, data-ownership]
---

# vcare Platform Landscape

How the services fit together. This is the "system of systems" view — each service's internals live
in its own repo; this doc only shows the seams. The centerpiece is the **three cross-service
integration cases** (Care → Identity), all synchronous, all with a **2s timeout + retry/backoff**,
but with **deliberately different failure policies**.

## C4 — Level 1: System Context
```
        ┌──────────┐         ┌──────────────────────────────────────────────┐
        │  Client  │ ──────▶ │                  vcare Platform                │
        │ (web/app)│  HTTPS  │   identity-service   +   care-service          │
        │ patient/ │         └──────────────────────────────────────────────┘
        │ doctor/  │                 │                    │
        │ admin    │                 │ email (verify/     │ video consultation
        └──────────┘                 ▼ reset)             ▼ (assumed provider)
                              ┌──────────────┐     ┌──────────────────┐
                              │ Email provider│     │ Video provider   │
                              │  (external)   │     │  (external)      │
                              └──────────────┘     └──────────────────┘
```

## C4 — Level 2: Containers & communication
```
                       user JWT (validated LOCALLY by Care via shared public key)
  Client ─HTTPS─▶ identity-service ◀───────────────────────────────────────────┐
                    │  ▲                                                         │
                    │  │ /internal/*  (service-token bearer, network-isolated)  │
                    │  │  Case 1: PATCH /internal/users/:id/status              │
                    │  │  Case 2: GET  /internal/users?ids=  (batched)          │
                    │  │  Case 3: PATCH /internal/users/:id/status→suspended    │
                    ▼  │                                                         │
              PostgreSQL (identity)                                             │
                                                                               │
  Client ─HTTPS─▶ care-service ────────────────────────────────────────────────┘
                    │        │                    │
                    ▼        ▼                    ▼
            PostgreSQL (care)  Redis (cache:   Video provider
                               hydration TTL,  (consultations)
                               idempotency)
```

- **Auth model:** Identity issues a signed JWT (short-lived access + rotating refresh) carrying
  `user_id` / `role` / `status`. Care validates it **locally** with the shared public key — **no
  per-request network call** to Identity. Service-to-service calls use a short-lived scoped
  **service token** (see [ADR 0003](../adr/0003-service-token-s2s-auth.md)).
- **Internal routes** (`/internal/*`) are **network-isolated** and reject user tokens; they accept
  only a bearer service token. Never trust a caller-supplied `X-User-Id`.
- **No shared database.** Care holds only `user_id` references to Identity — see
  [data-ownership.md](./data-ownership.md).

## Dependency graph (who depends on whom)
```
care-service ──sync HTTP (service token)──▶ identity-service   [the 3 integration cases]
identity-service ──(no runtime dependency on Care)──▶ —
identity-service ──exposes──▶ GET /internal/users?ids= , PATCH /internal/users/:id/status
care-service     ──exposes──▶ GET /internal/doctors/:userId/summary
```
- The dependency is **one-directional at runtime**: Care calls Identity. Identity does not call Care
  on any request path (Care's `/internal/doctors/:userId/summary` exists for future/back-office use).

## Cross-service calls (the three integration cases)

All are **Care → Identity**, **synchronous**, over `/internal/*` with a **service-token bearer**,
under a **2s timeout with retry/backoff**. What differs is the **failure policy** — and Cases 2 and
3 use the **same mechanism with opposite policies**, which is the core cross-service design lesson.

| Case | Direction | Endpoint | Sync? | Failure policy |
|---|---|---|---|---|
| **1 — Verification unlock** | Care → Identity | `PATCH /internal/users/:id/status` (→ `active`, or `rejected` on rejection) | Yes | **Required.** On admin approval Care records the decision, then flips account status. Neither service can complete verification alone; failure blocks activation and is retried. |
| **2 — Batch profile hydration** | Care → Identity | `GET /internal/users?ids=` (ONE batched call per search page) | Yes | **Degrade to cache / graceful.** Care stores only `user_id`; on a search it hydrates display names in a single batched call, cached short-TTL. If Identity is down, search still returns doctors, slots, and prices — only the **display name falls back**. Booking must never break. |
| **3 — Suspension** | Care → Identity | `PATCH /internal/users/:id/status` (→ `suspended`) | Yes | **Must NOT degrade.** Admin suspends → Care stops future bookings + flags upcoming consultations, then calls status→`suspended`; Identity revokes all refresh tokens so live sessions die. **Retries until success + alerts** on persistent failure. |

**The lesson:** Case 2 and Case 3 both call Identity synchronously over the same internal channel.
Case 2 is allowed to *fail soft* (a missing name is cosmetic; the marketplace stays up). Case 3 must
*never fail soft* (a still-active suspended account is a safety/compliance problem) — so it retries
to completion and pages a human. Same mechanism, opposite failure policy: **the policy is a
product/safety decision, not a transport detail.**

## Future nodes
- **Phase-2 AI service** — a triage/assistant service (ICD-10 coding, red-flag escalation) that will
  **authenticate against Identity** using the same JWT + service-token model. It is not built yet; it
  appears here so the landscape reserves its seam (Identity is the auth anchor for anything new).
