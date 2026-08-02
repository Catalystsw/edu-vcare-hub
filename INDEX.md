---
title: vcare Docs Hub — Index
owner: platform-team
service: vcare-platform
status: stable
last_verified: 2026-08-02
tags: [index, router, hub, platform]
related: [service-catalog, landscape, glossary]
---

# vcare Documentation Hub — Index

**Read this first.** The router for the whole system. Find where an answer lives, then open that
one doc. For how retrieval should escalate (hub → sibling repo → GitHub MCP → clone), see
[CLAUDE.md](./CLAUDE.md).

## Product (source of intent)
| Doc | Read it when you need to… |
|---|---|
| [product/prd.md](./product/prd.md) | read the original **Product Requirements Document** (MVP v1.0) — vision, users, entities, business rules (§8), permissions matrix (§9), flows, NFRs, Phase-2 AI. The "why" behind every spec. **§12 carries four amendments**: Phase-2a complaint parsing ([ADR 0007](./adr/0007-phase-2a-ai-inside-care.md)), Phase-2b/2c ICD-10 + RAG ([ADR 0008](./adr/0008-phase-2b-vector-store-inside-care.md)) and Phase-2d the booking agent ([ADR 0009](./adr/0009-phase-2d-booking-agent-inside-care.md)) all shipped **inside care-service**, not as the third service. |

## Understand the system
| Doc | Read it when you need to… |
|---|---|
| [architecture/overview.md](./architecture/overview.md) | get the platform architecture front door and route into the shards |
| [architecture/landscape.md](./architecture/landscape.md) | see both services, their stores, and the three cross-service integration cases (C4 + call table) |
| [architecture/data-ownership.md](./architecture/data-ownership.md) | know which service owns which data (single-writer map) |
| [architecture/capacity.md](./architecture/capacity.md) | see the platform scale tier and how shared infra is sized across services |
| [architecture/deployment.md](./architecture/deployment.md) | understand how the whole platform deploys (AWS/ECS/ALB, VPC, network isolation, CI/CD, environments) |
| [architecture/nfr-slo.md](./architecture/nfr-slo.md) | look up platform availability/latency/retention targets + the failure policies |
| [glossary.md](./glossary.md) | agree on what a term means ("consultation", "slot", "service token", "suspension") |

> **Where a doc belongs (altitude rule):** platform-wide architecture lives **here**; how one service is
> built lives in **that service's** `docs/`. See [adr/0004-doc-altitude-split.md](./adr/0004-doc-altitude-split.md).

## Find a service
| Doc | Read it when you need to… |
|---|---|
| [catalog/service-catalog.md](./catalog/service-catalog.md) | list every service, owner, repo, tier, status |
| [catalog/identity-service.card.md](./catalog/identity-service.card.md) | accounts, auth, roles, sessions, JWT + service-token issuance (card synced from spoke) |
| [catalog/care-service.card.md](./catalog/care-service.card.md) | the medical marketplace: doctors, schedules, consultations, records (card synced from spoke) |

The two cards above are **synced from their spokes** by `scripts/sync-from-spoke.sh` — do not edit
them here.

## Look up a contract (source of truth, synced from spokes)
| Contract | Service |
|---|---|
| [contracts/identity-service.openapi.yaml](./contracts/identity-service.openapi.yaml) | identity-service HTTP API (incl. `/internal/users`) |
| [contracts/care-service.openapi.yaml](./contracts/care-service.openapi.yaml) | care-service HTTP API (incl. `/internal/doctors/:userId/summary`) |

## Decisions
| Doc | Read it when you need to… |
|---|---|
| [adr/0001-two-services-identity-and-care.md](./adr/0001-two-services-identity-and-care.md) | understand why the platform is split into Identity vs Care |
| [adr/0002-hub-and-spoke-docs.md](./adr/0002-hub-and-spoke-docs.md) | understand where docs live and how the hub aggregates them |
| [adr/0003-service-token-s2s-auth.md](./adr/0003-service-token-s2s-auth.md) | understand how Care authenticates to Identity's internal routes |
| [adr/0004-doc-altitude-split.md](./adr/0004-doc-altitude-split.md) | know where a doc belongs — platform (hub) vs service (spoke) |
| [adr/0005-platform-scale-tier-and-slos.md](./adr/0005-platform-scale-tier-and-slos.md) | look up the platform scale tier and SLO targets |
| [adr/0006-platform-deployment-ecs-alb.md](./adr/0006-platform-deployment-ecs-alb.md) | understand the platform deployment convention (ECS + ALB, network isolation) |
| [adr/0007-phase-2a-ai-inside-care.md](./adr/0007-phase-2a-ai-inside-care.md) | understand why Phase-2a AI (complaint parsing) shipped **inside care-service** instead of the PRD's third service, and what still points at extracting it |
| [adr/0008-phase-2b-vector-store-inside-care.md](./adr/0008-phase-2b-vector-store-inside-care.md) | understand why the Phase-2b **vector store** (ICD-10 embeddings, pgvector) also shipped inside care-service — and why ADR 0007's stated extraction trigger fired without being acted on |
| [adr/0009-phase-2d-booking-agent-inside-care.md](./adr/0009-phase-2d-booking-agent-inside-care.md) | understand why the Phase-2d **booking agent** (tool calling, a real state change) also shipped inside care-service — the second arm of the extraction trigger firing, and what the platform gets instead: the model proposes, a human confirms, Care's existing booking service executes |

## Freshness
Every doc carries `last_verified`. Run `scripts/check-freshness.sh` to flag stale/unstamped docs.
Wiring this (plus link + contract-drift checks) into CI is deferred — see [TODO.md](./TODO.md).
