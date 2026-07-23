---
title: "ADR 0002: Hub-and-spoke documentation with CI sync"
owner: platform-team
service: vcare-platform
status: accepted
date: 2026-07-23
last_verified: 2026-07-23
tags: [adr, decision, documentation, ai]
related: [adr-0001]
---

# ADR 0002 — Hub-and-spoke documentation with CI sync

- **Status:** Accepted
- **Date:** 2026-07-23
- **Deciders:** platform-team

## Context
With two independently deployable services (soon more), an AI agent or a human needs cross-service
context — contracts, ownership, who-calls-whom — without cloning every repo. Options: docs live only
in each repo (no whole-system view), a hand-maintained central docs repo (drifts immediately), or a
central repo populated by automation from the spokes.

## Decision
**Docs live in each service repo (source of truth). This hub repo aggregates the cross-cutting
subset via CI** — service card + contracts + org-level architecture/ADRs/glossary. The hub is never
hand-edited for synced content: `catalog/*.card.md` and `contracts/*.yaml` are produced by
`scripts/sync-from-spoke.sh` from `vcare-identity-api` and `vcare-care-api`. The hub authors only its
own cross-cutting content (INDEX, architecture, ADRs, glossary) and ships **no `.claude/`** — it runs
no dev workflow.

Agents follow a retrieval escalation: local grep → hub `INDEX.md` → hub content → sibling repo on
disk (ASK if unsure it's cloned) → GitHub MCP peek → clone (only to actually work). See the hub
[CLAUDE.md](../CLAUDE.md).

## Consequences
- ➕ One place to understand the whole system; per-service docs stay truthful next to their code.
- ➕ Cheap for agents: read the hub, don't clone the fleet.
- ➕ Drift is detectable: `scripts/check-freshness.sh` flags stale/unstamped `last_verified`, and a
  future CI job can diff synced copies against their source.
- ➖ Requires the sync job + a metadata convention (frontmatter with `sync_to_hub`/`synced_from`).
- ➖ A semantic-search layer (docs MCP) is deferred — the hub `INDEX.md` is the router until volume
  forces it (see [TODO.md](../TODO.md)).

## Alternatives considered
- **Per-repo docs only** — no whole-system view; agents must clone everything. Rejected.
- **Hand-maintained docs hub** — guaranteed drift. Rejected.
