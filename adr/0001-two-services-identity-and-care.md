---
title: "ADR 0001: Split the platform into identity-service and care-service"
owner: platform-team
service: vcare-platform
status: accepted
date: 2026-07-23
last_verified: 2026-07-23
tags: [adr, decision, architecture, services]
related: [landscape, data-ownership, adr-0003]
---

# ADR 0001 — Split the platform into identity-service and care-service

- **Status:** Accepted
- **Date:** 2026-07-23
- **Deciders:** platform-team

## Context
vcare is a medical marketplace: patients search doctors, book consultations, and hold medical
records; admins vet doctors and enforce suspensions. Two very different concerns live inside that:
**who a user is** (accounts, credentials, roles, sessions) and **the medical marketplace itself**
(doctors, schedules, consultations, clinical records). We had to decide whether to build one service
or split identity out from care.

The two concerns differ on every axis that usually justifies a boundary:
- **Traffic shape.** Identity is called on essentially every authenticated request (token issuance,
  refresh, status) — a small, uniform, latency-critical workload. Care carries bursty
  **search/booking hot paths** with heavier, query-shaped load.
- **Scaling triggers.** Identity scales with *active user/session count*; Care scales with *search
  and booking volume*. Coupling them forces one to be sized for the other's spikes.
- **Data sensitivity / retention.** Care holds **clinical data** (medical records, attachments) with
  strict retention/compliance needs. Credentials and clinical records have different blast radius,
  different audit rules, and are better isolated in separate stores.
- **Consumers.** Identity is a horizontal dependency for *anything* that authenticates — including a
  Phase-2 AI service. Care is the domain product. A shared auth anchor should not be entangled with
  marketplace release cycles.

## Decision
Ship **two independently deployable services, each with its own database**:
- **identity-service** (`vcare-identity-api`) — accounts, auth, roles, sessions, email
  verification, password reset, account status. Issues JWTs and short-lived service tokens; exposes
  `GET /internal/users?ids=` and `PATCH /internal/users/:id/status`.
- **care-service** (`vcare-care-api`) — the marketplace: doctor profiles/vetting, specialties,
  availability, consultations, patient profiles, medical records, help content, audit logs. Holds
  only `user_id` references to Identity; exposes `GET /internal/doctors/:userId/summary`.

Cross-service interaction is **synchronous over network-isolated `/internal/*` routes** with a
service token — see [ADR 0003](./0003-service-token-s2s-auth.md) and the three integration cases in
[landscape.md](../architecture/landscape.md).

## Consequences
- ➕ Each service scales and deploys on its own trigger; a Care search spike doesn't threaten token
  issuance.
- ➕ Clinical data is isolated in Care's store with its own retention/audit posture; credentials live
  only in Identity.
- ➕ Identity is a clean auth anchor a future AI service can authenticate against without touching
  Care.
- ➖ Cross-service reads become network calls with failure policies (the whole point of the three
  integration cases) instead of a local join.
- ➖ Two stores means no cross-database transaction; workflows like verification and suspension must
  be designed as ordered, retryable steps.

## Alternatives considered
- **One combined service** — rejected: entangles credential auth with clinical data, sizes one
  workload for the other's spikes, and blocks a shared auth anchor for future services.
- **Three+ services from day one** (e.g. splitting scheduling or records out of Care) — rejected as
  premature; those share Care's data and traffic shape and haven't earned a boundary yet.
