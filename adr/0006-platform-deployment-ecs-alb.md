---
title: "ADR 0006: Platform deployment convention (ECS Fargate + ALB)"
owner: platform-team
service: vcare-platform
status: accepted
date: 2026-07-23
last_verified: 2026-07-23
tags: [adr, decision, deployment, devops, ecs, alb, platform]
related: [deployment, capacity, nfr-slo, adr-0004]
---

# ADR 0006 — Platform deployment convention (ECS Fargate + ALB)

- **Status:** Accepted
- **Date:** 2026-07-23
- **Deciders:** platform-team

## Context
Both services need a deployment substrate and — binding — a way to keep every `/internal/*` surface
**network-isolated** (hub [ADR 0003](./0003-service-token-s2s-auth.md)). The runtime, isolation
pattern, data-tier shape, and CI/CD are **platform-altitude** conventions ([ADR 0004](./0004-doc-altitude-split.md))
that each service adopts and refines. Descriptive detail: [deployment.md](../architecture/deployment.md).

## Decision
Run on **AWS ECS Fargate behind an Application Load Balancer**, one ECS service per platform service:
- **Autoscaling** via ECS target-tracking, with the **scaling signal chosen per service** (Identity →
  CPU because argon2-bound; Care → request/concurrency). Min ≥2 tasks across ≥2 AZs; max capped to the
  DB connection budget.
- **`/internal/*` network isolation:** a **public** internet-facing ALB for user-facing routes and a
  separate **`scheme=internal`** ALB in private subnets, its security group accepting traffic **only from
  the calling service's security group**. Isolation is enforced at the network layer.
- **Data tier:** RDS Postgres Multi-AZ + read replica per service; **PgBouncer** transaction pooling so
  app-tier autoscaling cannot exhaust Postgres connections. **ElastiCache Redis** Multi-AZ with failover.
- **Secrets** from Secrets Manager / SSM, env-injected, `zod`-validated at boot, no defaults.
- **CI/CD:** ECR → ECS rolling deploy; **migrations run as a pre-deploy one-off task** (append-only
  migrations → zero-downtime). Scheduled work off the request path via EventBridge → ECS tasks.
- **Environments:** dev → staging → production, each an isolated VPC with its own RDS/Redis + secrets.

Each service documents only its **own** specifics (e.g. Identity's two-ALB split + CPU autoscale) in its
`docs/architecture/operations.md`, linking here.

## Consequences
- ➕ One deployment convention across services; `/internal` isolation is a network guarantee, not just
  code.
- ➕ Per-service autoscaling signal avoids sizing a CPU-bound service like a request-bound one.
- ➖ Two ALBs + PgBouncer are extra infra to run and monitor.
- ➖ Single region — regional outage not survived; multi-region deferred, bounded by graceful degradation.

## Alternatives considered
- **Kubernetes (EKS):** NetworkPolicy + HPA; more portable, more operational surface. A reasonable future
  migration; not chosen for MVP.
- **Plain VMs / Docker Compose:** no autoscaling for CPU-bound load, manual `/internal` isolation.
  Rejected.
