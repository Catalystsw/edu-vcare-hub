---
title: "ADR 0003: Service-token (client-credentials) service-to-service auth"
owner: platform-team
service: vcare-platform
status: accepted
date: 2026-07-23
last_verified: 2026-07-23
tags: [adr, decision, security, auth, s2s]
related: [adr-0001, landscape, data-ownership]
---

# ADR 0003 — Service-token (client-credentials) service-to-service auth

- **Status:** Accepted
- **Date:** 2026-07-23
- **Deciders:** platform-team

## Context
care-service must call identity-service on the three integration cases (verification unlock, batch
profile hydration, suspension — see [landscape.md](../architecture/landscape.md)). These calls hit
`/internal/*` routes that read and mutate account data. We need to authenticate **the calling
service** (not an end user), without a shared database and without a static forever-key that becomes
a standing liability.

For end-user requests the model is already settled: Identity issues a signed JWT (short-lived access
+ rotating refresh) carrying `user_id`/`role`/`status`, and Care validates it **locally** with the
shared public key — no per-request network call to Identity. Service-to-service auth needs a
separate, non-user credential.

## Decision
Use **client-credentials → short-lived scoped service token**:
1. Care holds `SERVICE_CLIENT_ID` / `SERVICE_CLIENT_SECRET`.
2. Care exchanges them at Identity for a **short-lived, scoped service token**.
3. Care sends that token as a **bearer** on `/internal/*` calls.

Enforcement rules:
- **`/internal/*` routes are network-isolated** and accept **only** a service token — they **reject
  user tokens** outright.
- **Never trust a caller-supplied `X-User-Id`** (or any caller-asserted identity header); the target
  user id is a path/query parameter authorized by the service token's scope, not by a header the
  caller sets.
- **No shared database** — the only way across the boundary is these authenticated calls.
- **No static forever-key** — the long-lived secret only *mints* short-lived tokens; a leaked token
  expires quickly and scope limits its blast radius.

## Consequences
- ➕ Compromise of a service token is time- and scope-bounded, not permanent.
- ➕ Internal routes can't be reached by a stolen user JWT or a spoofed identity header.
- ➕ End-user auth stays a **local** JWT validation (fast path), independent of this s2s mechanism.
- ➖ Care must handle token acquisition, caching, and refresh, plus the 2s-timeout + retry/backoff
   policy that each integration case layers on top.
- ➖ Identity must run a token-exchange endpoint and manage client credentials + scopes.

## Alternatives considered
- **Shared database** — rejected: destroys the boundary and the single-writer rule
  ([data-ownership.md](../architecture/data-ownership.md)).
- **Static shared API key (forever-key)** — rejected: a standing secret with unbounded blast radius
  on leak.
- **Forwarding the end-user's JWT to `/internal/*`** — rejected: internal mutations (status changes,
  token revocation) are service actions, not user actions; user tokens must not reach internal
  routes.
- **Trusting `X-User-Id` from the caller** — rejected: caller-asserted identity is spoofable.
