# Hub — Deferred (TODO)

Things intentionally **not** built yet. Captured here so they're a decision, not a gap.

## CI / automation (deferred — do later)
- [ ] **Docs-lint CI** — wire a GitHub Actions workflow that runs on every hub PR:
  - `scripts/check-freshness.sh` (frontmatter `last_verified` freshness) — already written, run manually for now.
  - a broken-internal-link check (no automated guard yet — reviewers eyeball links today).
  - **contract-drift**: check out each spoke in CI and `diff` `contracts/<svc>.*` here against the
    spoke's `contracts/*` (fail on drift). Today the sync just copies; there's no automated guard.
- [ ] **Sync trigger** — have each spoke's CI call `scripts/sync-from-spoke.sh` on merge to main and
  open a hub PR (today it's run manually).

## Discoverability (later)
- [ ] Semantic search / **docs-MCP** over the hub corpus. Deferred — the `INDEX.md` router is the
  retrieval mechanism until volume forces it.

## Ownership upkeep
- [ ] **Ownership stamping** — as new tables/domains land in a spoke, keep `glossary.md` and
  `architecture/data-ownership.md` rolled up, and confirm each row still has exactly one writer.
