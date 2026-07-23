---
title: Service Catalog
owner: platform-team
service: vcare-platform
status: stable
last_verified: 2026-07-23
tags: [catalog, services, ownership]
related: [landscape, data-ownership]
---

# Service Catalog

Every service on the vcare platform. One row per service; details live in each service's card
(synced from its repo). This table is the entry point for "what exists and who owns it".

| Service | Repo | Owner | Tier | Status | Card |
|---|---|---|---|---|---|
| identity-service | `vcare-identity-api` | identity-team | 1 (sync, critical path) | active | [card](./identity-service.card.md) |
| care-service | `vcare-care-api` | care-team | 1 (sync, critical path — search/booking hot paths) | active | [card](./care-service.card.md) |

## Tiers
- **Tier 1** — in the synchronous critical path; an outage is a platform outage. Both vcare services
  are Tier 1: Identity gates every authenticated request, and Care owns the search/booking hot
  paths. Note the tiers describe *criticality*, not *coupling* — see
  [landscape.md](../architecture/landscape.md) for which cross-service calls degrade gracefully and
  which must not.

## Adding a service
1. In the new service repo: create `docs/service-card.md` with the frontmatter `sync_to_hub:`
   pointing at `catalog/<service>.card.md`, plus a `contracts/` dir with its OpenAPI.
2. Wire the service's CI to run the hub sync (see [scripts/sync-from-spoke.sh](../scripts/sync-from-spoke.sh)).
3. Add a row here and a node to [architecture/landscape.md](../architecture/landscape.md).
