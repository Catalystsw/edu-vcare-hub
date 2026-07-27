# CLAUDE.md — vcare Documentation Hub

This repo is the **documentation hub** for the vcare platform. It does **not** contain application
code, and it deliberately has **no `.claude/` directory** — the hub runs no dev workflow. It
aggregates the *cross-cutting* subset of every service's docs so that a human or an AI agent can
understand the whole system from one place — without cloning every service.

## The hub-and-spoke model

```
   spoke repos (own their docs)                 this hub (aggregated view)
 ┌───────────────────────────┐   CI sync    ┌──────────────────────────────┐
 │ vcare-identity-api        │ ───────────▶ │ catalog/  (service cards)     │
 │   (identity-service)      │  card +      │ contracts/ (synced OpenAPI)   │
 │   docs/, contracts/       │  contracts   │                              │
 ├───────────────────────────┤              │ architecture/ (landscape,     │
 │ vcare-care-api            │ ───────────▶ │               data-ownership) │
 │   (care-service)          │              │ adr/  glossary.md  INDEX.md    │
 │   docs/, contracts/       │              └──────────────────────────────┘
 └───────────────────────────┘
```

**Source-of-truth rule:** per-service docs live **in the service repo**, next to the code, so they
stay truthful. This hub holds only the aggregated *subset* (service card + contracts + org-level
architecture/ADRs/glossary). Synced artifacts (`catalog/*.card.md`, `contracts/*.yaml`) are populated by
**CI sync** (`scripts/sync-from-spoke.sh`), never hand-copied — if a card here disagrees with the spoke,
the spoke wins and the sync is stale. The org-level architecture docs are **hub-authored** (not synced).

**Doc altitude — the placement rule (binding, [ADR 0004](./adr/0004-doc-altitude-split.md)):** docs live
by **altitude**, not by who first wrote them.
- **Platform altitude → here (`architecture/`, hub-authored):** anything that spans or compares services
  or is needed to understand the whole system — `overview.md`, `landscape.md`, `data-ownership.md`,
  `capacity.md` (platform scale tier + shared-infra sizing), `deployment.md` (AWS/ECS/ALB conventions,
  VPC, network isolation, CI/CD, environments), `nfr-slo.md` (availability/latency/retention +
  failure policies), and ADRs whose consequences cross services.
- **Service altitude → the spoke (`<service>/docs/architecture/`):** how **one** service is built — its
  own overview/data-model/api/security, its **service-specific** capacity (e.g. Identity's argon2
  budget) and operations (its exact ALB/pooling setup), and service-local ADRs.
- **Read:** platform/big-picture question → start at `INDEX.md` here. Service-internal → that spoke.
  **Write:** describes the platform / needed to reason across services → hub; concerns one service's
  internals → that spoke, with an **up-link** here. **Never duplicate** — the lower doc links up.

## How an agent should retrieve docs (escalation — cheapest first)

Do **not** clone repos to read them. Escalate only when the cheaper step didn't answer it:

1. **Current service** — if you're working in a service repo, grep it locally.
2. **Hub `INDEX.md`** — the router. Where does the answer live?
3. **Hub content** — most cross-service questions (a contract, who-owns-what, who-calls-whom) are
   answered *here*. Stop.
4. **Sibling repo checked out locally?** If you need a detail the hub doesn't carry, first check
   whether that service's repo is present next to this one (e.g. `../vcare-identity-api`,
   `../vcare-care-api`). If it is, read its docs **directly on disk**. **If you're not sure whether
   it's checked out, ASK the user** ("Is `<service>` cloned locally?") before reaching out — don't
   assume it isn't.
5. **GitHub MCP peek** — only if the repo is **not** local, read the specific file live via GitHub
   MCP. Still no clone.
6. **Clone** — only when you are going to actually **change or run** that other service.

## What lives here
| Path | What |
|---|---|
| `INDEX.md` | top-level router across all services — READ FIRST |
| `catalog/` | service catalog + one card per service (cards synced from spokes) |
| `contracts/` | synced OpenAPI from each spoke |
| `architecture/` | platform-altitude architecture (hub-authored): `overview`, `landscape` (C4 + cross-service calls), `data-ownership`, `capacity`, `deployment`, `nfr-slo` — see the altitude rule above |
| `adr/` | org-level architecture decisions (incl. [0004](./adr/0004-doc-altitude-split.md), the doc-altitude split) |
| `glossary.md` | ubiquitous language — shared terms, defined once |
| `scripts/` | `sync-from-spoke.sh` (aggregate a spoke) + `check-freshness.sh` (drift check, run manually) |
| `TODO.md` | deferred: CI docs-lint, contract-drift automation, docs-MCP search |

## Spokes own the dev workflow, the hub does not
Each spoke runs the full per-module workflow (`/brainstorm → /construct-spec → /develop →
/write-tests → /manual-qa → /review-code → /update-docs`) with its own `.claude/` commands + agents.
The hub does **not** run that workflow and ships **no `.claude/`** — it only aggregates the
cross-cutting subset (card + contracts + org architecture/ADRs/glossary). Drift prevention
(freshness/link/contract-drift in CI) is deferred — see `TODO.md`.
