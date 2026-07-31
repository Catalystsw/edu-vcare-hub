---
title: "ADR 0007: Phase-2a AI (complaint parsing) ships inside care-service, not as the third service"
owner: platform-team
service: vcare-platform
status: accepted
date: 2026-07-31
last_verified: 2026-07-31
tags: [adr, decision, ai, llm, phase-2, boundaries, platform]
related: [prd, landscape, data-ownership, adr-0001, adr-0004]
---

# ADR 0007 — Phase-2a AI (complaint parsing) ships **inside** care-service

- **Status:** Accepted
- **Date:** 2026-07-31
- **Deciders:** platform-team + the project owner

## Context
[PRD §12](../product/prd.md#12-phase-2--ai-capabilities) states that Phase-2 AI is delivered as a
**third service** ("AI & Retrieval"), on the grounds that it has different dependencies (vector
store, model providers), a different cost profile (per-token) and different scaling behavior, and
that its tools would reach Care over the existing service-token flow (hub
[ADR 0003](./0003-service-token-s2s-auth.md)).

Phase 2a implements **one** of the five capabilities — LLM complaint parsing — and only its
non-retrieval half: no vector store, no embeddings, no corpus, no tool calling. Standing up a third
repo, deployment, CI, service-token client and `/internal` consumer for one synchronous, stateless
call is disproportionate to the goal of this phase, which is to learn the LLM-integration concerns
themselves.

This is a **platform-boundary** fact — the landscape gains no node, but a Tier-1 service gains a
third-party, per-token dependency — so it is recorded here rather than only in the spoke
([ADR 0004](./0004-doc-altitude-split.md)).

## Decision
**Phase 2a complaint parsing is built as a module inside care-service** (`src/app/ai/` plus a
provider seam at `src/lib/llm-client/`), not as the third service the PRD describes. This is a
deliberate, recorded deviation for a learning build — **not** a revision of the target architecture.

The service-side design, constraints and extraction path are care-service's
[ADR 0010](../../vcare-care-api/docs/adr/0010-llm-integration-inside-care.md); the boundary-relevant
guarantees are:

- **The platform landscape is unchanged.** No new node, no new service-to-service edge, no new
  `/internal` surface. Identity is untouched, and no sibling service consumes anything AI-related.
- **Care owns one new table, `ai_inferences`** — an advisory spend-and-outcome record, not clinical
  data. It holds **no raw complaint text** (only a SHA-256 fingerprint and a character count) and is
  hard-deleted after 30 days. Care's single-writer position in
  [data-ownership.md](../architecture/data-ownership.md) is unaffected.
- **A new external dependency for Care only:** the OpenAI Responses API. It is kill-switched
  (`AI_ENABLED`, default off), token-budgeted with a fail-closed guard, circuit-broken, and **never
  probed by `/api/health`** — so it cannot affect Care's readiness or the platform's availability SLO.
- **The dependency edge is one-way and tested:** nothing in Care depends on the AI module, so the
  surface can be disabled or removed without touching a core path.

**PRD §12 keeps its intent** — the remaining four capabilities (pre-consult summary, ICD-10, help
RAG, booking agent) are still expected to live in the separate AI & Retrieval service, and the first
of them that needs a vector store or tool calling is the trigger to extract the Phase-2a module along
the path in ADR 0010. PRD §12 carries an amendment note recording what actually shipped.

## Consequences
- ➕ Phase 2a ships without a new repo, deployment, CI pipeline, service-token client or `/internal`
  consumer; the platform boundary set in [ADR 0001](./0001-two-services-identity-and-care.md) is
  unchanged.
- ➕ The landscape and data-ownership maps stay accurate with only Care's own card and contract
  changing (re-synced from the spoke, not hand-copied).
- ➖ A Tier-1 service now carries a **per-token cost profile and a third-party availability
  dependency** it did not have. Bounded by the kill switch, budgets and breaker — those mitigations
  are load-bearing, and losing any of them would make this decision wrong.
- ➖ The PRD and the as-built system now disagree unless the amendment is read; anyone reasoning from
  "AI is a separate service" will be wrong about Phase 2a.
- ➖ **The safety promise in PRD §12 ("red-flag symptoms escalate to a human immediately") is not yet
  met.** There is no notification service; escalation is a flag plus an audit entry plus a `warn`
  log, and the red-flag detection is not clinically validated and is English-only. This is a known,
  documented gap, not an implementation detail.
- ➖ A precedent exists for putting a capability in a service the PRD assigned elsewhere. It is scoped
  to this one capability in this one phase.

## Alternatives considered
- **Build the AI & Retrieval service now (as PRD §12 says).** The right destination; the wrong time
  for a single stateless call. Deferred, with a written extraction path rather than an open question.
- **Defer complaint parsing until the third service exists.** Ships nothing and learns nothing about
  the concerns (prompt-injection defense, structured outputs, spend control, provider failure policy)
  that the phase exists to exercise.
- **Amend PRD §12 to say AI belongs in Care permanently.** Rejected — the retrieval-shaped
  capabilities genuinely need a different substrate; that reasoning was not invalidated by shipping
  one LLM call.
