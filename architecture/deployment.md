---
title: vcare Platform — Deployment Topology
owner: platform-team
service: vcare-platform
status: stable
last_verified: 2026-07-23
tags: [architecture, deployment, devops, aws, ecs, alb, platform]
related: [overview, capacity, nfr-slo, landscape]
---

# vcare Platform — Deployment Topology

The **platform-altitude** deployment conventions every service follows. A service's own specifics (its
exact task sizing, its bottleneck-mitigation table) live in that service's
`docs/architecture/operations.md`; this page is the shared shape and links down. Decision record:
[ADR 0006](../adr/0006-platform-deployment-ecs-alb.md).

## Runtime convention
- **AWS ECS Fargate** behind an **Application Load Balancer**, one ECS service per platform service.
- **Horizontal autoscaling** via ECS target-tracking. The **scaling signal is per-service** — Identity
  tracks **CPU** (argon2-bound), Care tracks request/concurrency ([capacity.md](./capacity.md)).
- **Min ≥2 tasks across ≥2 AZs** for HA; **max capped** to each service's DB connection budget.

## Network isolation of `/internal/*` (binding)
Every service's `/internal/*` surface must be **unreachable from the public internet** and accept
**only service tokens** (CLAUDE.md §14 in each spoke; hub
[ADR 0003](../adr/0003-service-token-s2s-auth.md)). The platform convention:
- A **public, internet-facing ALB** serves the user-facing surface (`/auth`, `/users`, `/api/health`,
  etc.) with HTTPS + WAF rate rules on abuse-prone endpoints.
- A separate **`scheme=internal` ALB** in private subnets serves `/internal/*`, its security group
  accepting traffic **only from the calling service's security group**. Callers reach it at an internal
  DNS name (e.g. `identity.vcare.internal`).

This enforces isolation at the **network layer**, not just in application code.

## Data & cache tier
- **RDS Postgres Multi-AZ** primary + **read replica** per service; reads (internal hydration, list
  endpoints) routed to the replica. **PgBouncer** (transaction pooling) fronts RDS so app-tier
  autoscaling cannot exhaust Postgres connections.
- **ElastiCache Redis Multi-AZ** with automatic failover per service; graceful degradation on loss.
- **Object storage (S3), private + encrypted**, for file blobs (Care's verification documents + record
  attachments). Services store only keys and serve **presigned, expiring URLs** — blobs never transit the
  app tier (Care ADR 0006). A lifecycle sweep removes orphaned keys.

## Secrets
All secrets come from **AWS Secrets Manager / SSM Parameter Store**, injected as env at task start,
`zod`-validated at boot with **no defaults on secrets**. Never baked into images. This covers JWT keys
(distributed via env config — no JWKS, see Identity ADR 0007), service credentials, DB/Redis URLs, and
algorithm parameters.

## Health checks
- **ALB target-group health** hits a **shallow liveness** (process up) so a transient dependency blip
  does not deregister every task at once.
- **`GET /api/health`** is the **deep** check (verifies the service's DB **and** Redis; 200 ok / 503
  degraded) used for readiness/triage/alerting, not as the sole ALB gate.

## CI/CD convention
- Build → push to **ECR** → **ECS rolling deploy** (blue/green via CodeDeploy optional).
- **Migrations run as a pre-deploy one-off ECS task**. Migrations are **append-only/additive** (each
  spoke's migration rules), so the old and new task revisions tolerate the same schema → **zero-downtime**
  rollout.
- **Scheduled work off the request path** via EventBridge-triggered ECS tasks (e.g. Identity's
  refresh-token pruning). Long/async work (email) never blocks a state change.

## Environments
Standard progression — **dev → staging → production** — each an isolated VPC with its own RDS/Redis and
its own secret set. Internal ALB security-group rules are per-environment (Care-in-staging reaches
Identity-in-staging only).

## Observability
Structured JSON logs → CloudWatch Logs; metrics + alarms → CloudWatch. Alarm hard on the
**must-not-degrade** paths (e.g. Case 3 suspension failures) and on each service's saturation signal.
Per-service signal lists live in each spoke's `observability.md`.
