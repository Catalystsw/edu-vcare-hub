---
title: vcare Platform Landscape (System of Systems)
owner: platform-team
service: vcare-platform
status: stable
last_verified: 2026-08-02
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
        │ admin    │                 │ email (verify/     │ object storage
        └──────────┘                 ▼ reset)             ▼ (files: S3)
                              ┌──────────────┐     ┌──────────────────┐
                              │ Email provider│     │ Object storage   │
                              │  (external)   │     │  (S3, Care files)│
                              └──────────────┘     └──────────────────┘
```
> **No video-provider integration.** Doctors paste their own meeting link per consultation; Care stores
> and gates it (Care ADR 0009). The platform has no runtime dependency on a conferencing vendor.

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
            PostgreSQL (care)  Redis (cache:   Object storage (S3)
             + read replica    hydration TTL,  verification docs +
                               idempotency,    record attachments
                               availability)   (presigned URLs)
```

- **Auth model:** Identity issues a signed JWT (short-lived access + rotating refresh) carrying
  `user_id` / `role` / `status`. Care validates it **locally** with Identity's **public key, distributed
  via env config** (asymmetric signing; no JWKS endpoint) — **no per-request network call** to Identity.
  Service-to-service calls use a short-lived scoped **service token** obtained from
  `POST /internal/auth/token` (see [ADR 0003](../adr/0003-service-token-s2s-auth.md)).
- **Internal routes** (`/internal/*`) are **network-isolated** and reject user tokens; they accept
  only a bearer service token. Never trust a caller-supplied `X-User-Id`.
- **No shared database.** Care holds only `user_id` references to Identity — see
  [data-ownership.md](./data-ownership.md).

## Dependency graph (who depends on whom)
```
care-service ──sync HTTP (service token)──▶ identity-service   [the 3 integration cases]
identity-service ──(no runtime dependency on Care)──▶ —
identity-service ──exposes──▶ POST /internal/auth/token (S2S token exchange) , GET /internal/users?ids= (max 100) , PATCH /internal/users/:id/status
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
- **Phase-2 AI service** — a triage/assistant service that will **authenticate against Identity**
  using the same JWT + service-token model. It is **still not built**, and the landscape reserves its
  seam (Identity is the auth anchor for anything new).

  > **Amended 2026-07-31.** Two of the capabilities this node was reserved for have since shipped
  > **inside care-service** instead: complaint parsing (Phase 2a, hub
  > [ADR 0007](../adr/0007-phase-2a-ai-inside-care.md)) and **ICD-10 coding via embeddings + pgvector**
  > (Phase 2b, hub [ADR 0008](../adr/0008-phase-2b-vector-store-inside-care.md)). Neither added a node
  > or an edge to this landscape — both are Care-internal, kill-switched, and invisible to Identity —
  > but the node above is now **two capabilities lighter than planned**, and ADR 0007's stated
  > extraction trigger fired once without being acted on. The revised trigger is a capability needing
  > Care's **own** data in the vector store (help RAG, pre-consult summary) or tool calling with real
  > state changes (booking agent). Red-flag escalation also remains unbuilt: today it is a flag plus
  > an audit entry, with no notification service to page anyone.

  > **Amended 2026-08-02.** A **third** capability has shipped inside care-service: the **Phase-2d
  > booking agent** (OpenAI tool calling — hub
  > [ADR 0009](../adr/0009-phase-2d-booking-agent-inside-care.md)). This is the *tool calling with
  > real state changes* arm of the trigger above, so **both** stated arms have now fired without
  > extraction. It still adds **no node, no edge and no `/internal` surface** to this landscape, and
  > **no owned data**: its state is Redis-only and its record is two `audit_logs` actions. The reason
  > it does not move the boundary is that **the model never writes** — its tools are read-only, it
  > produces an offer, a human confirms it, and Care's existing booking service executes it, so the
  > platform's most contended invariant (a doctor is never double-booked) still has exactly one
  > implementation. The remaining trigger is a capability needing Care's **own** data in a retrieval
  > or generation loop, or this module growing into a fleet of agents.
