# vcare-hub — Documentation Hub

> [!IMPORTANT]
> **Educational project — not for production or commercial use.** This repository is teaching and
> demo material for Catalyst's *AI for Backend* course. It has not been fully audited and comes with
> no warranty. See [DISCLAIMER.md](./DISCLAIMER.md) and the [license](./LICENSE.md)
> (PolyForm Noncommercial 1.0.0).

The aggregated, cross-service documentation hub for the vcare platform. **No application code** —
this repo answers "how does the whole system fit together?" so an AI agent (or a human) doesn't have
to clone every service.

**Start at [`INDEX.md`](./INDEX.md).** How docs get here and how an agent should retrieve them is in
[`CLAUDE.md`](./CLAUDE.md).

Spokes aggregated here:
- `identity-service` → `../vcare-identity-api`
- `care-service` → `../vcare-care-api`

Docs live in each spoke (source of truth); the hub's service **cards** (`catalog/*.card.md`) and
**contracts** (`contracts/*.yaml`) are populated by `scripts/sync-from-spoke.sh`, and freshness is
checked with `scripts/check-freshness.sh`. Everything else here (INDEX, architecture, ADRs,
glossary) is authored in the hub.
