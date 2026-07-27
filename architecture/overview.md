---
title: vcare Platform — Architecture Overview
owner: platform-team
service: vcare-platform
status: stable
last_verified: 2026-07-23
tags: [architecture, overview, platform, router]
related: [landscape, data-ownership, capacity, deployment, nfr-slo]
---

# vcare Platform — Architecture Overview

The **platform-altitude** front door for architecture. Anything here spans or compares services; how a
single service is built internally lives in **that service's** `docs/architecture/` (see the
[doc-altitude rule](../adr/0004-doc-altitude-split.md)). Read order: this page → the shard you need.

## The system in one paragraph
The vcare platform is **two independently deployable backend services** — **identity-service** (the
authentication authority: accounts, roles, sessions, JWT issuance) and **care-service** (the clinical
marketplace: doctors, scheduling, consultations, records). Clients talk to both over HTTPS. Care
validates Identity-issued JWTs **locally** with Identity's public key (no per-request call) and reaches
Identity only over the network-isolated `/internal/*` surface for the three cross-service cases. There
is **no shared database** — each service owns its own store.

## Platform architecture shards
| Shard | Platform-altitude question it answers |
|---|---|
| [landscape.md](./landscape.md) | How do the services fit together? (C4 context/containers, dependency graph, the three integration cases + failure policies.) |
| [data-ownership.md](./data-ownership.md) | Which service is the single writer of which data? |
| [capacity.md](./capacity.md) | What scale tier is the platform designed for, and how is shared infra sized across services? |
| [deployment.md](./deployment.md) | How is the whole platform deployed? (AWS/ECS/ALB conventions, VPC, network isolation, CI/CD, environments.) |
| [nfr-slo.md](./nfr-slo.md) | What availability / latency / retention targets apply, and where do the degrade-vs-must-not-degrade policies bind? |

## Where service-internal detail lives
Each service keeps its own architecture docs for how *it* is built. Do not duplicate them here — link to
them:
- **identity-service** → `../vcare-identity-api/docs/architecture/` (its overview, data-model, security, sessions-tokens, its service-specific capacity + operations).
- **care-service** → `../vcare-care-api/docs/architecture/` (its overview, scheduling/slots, consultations, medical-records, integration-and-resilience, security-and-privacy).

## The one rule that keeps this a platform, not a distributed monolith
**Single-writer data ownership + local JWT validation + a network-isolated `/internal/*` door.** No
service reads another's database; cross-service needs go through the API or the JWT. This is what lets
each service deploy on its own cadence — see [data-ownership.md](./data-ownership.md) and
[landscape.md](./landscape.md).
