---
title: "ADR 0009: Phase-2d booking agent (tool calling) ships inside care-service"
owner: platform-team
service: vcare-platform
status: accepted
date: 2026-08-02
last_verified: 2026-08-02
tags: [adr, decision, ai, tool-calling, function-calling, booking-agent, phase-2, boundaries, platform]
related: [prd, landscape, data-ownership, adr-0001, adr-0004, adr-0007, adr-0008]
---

# ADR 0009 — Phase-2d booking agent (tool calling) ships **inside** care-service

- **Status:** Accepted
- **Date:** 2026-08-02
- **Deciders:** platform-team + the project owner

## Context

Hub [ADR 0008](./0008-phase-2b-vector-store-inside-care.md) deferred extraction a second time and
left a **binding revised trigger** with two arms:

> 1. a capability requiring **Care's own data** in the vector store …; **or**
> 2. **tool calling with real state changes** — the booking agent.

Phase 2d **is** the booking agent. **The second arm has now fired**, and this ADR records that the
platform again chose not to act on it — because a deferral that is not written down becomes an
architecture nobody decided on. Both arms of ADR 0007's original trigger have now fired without
extraction.

What changes the calculus relative to ADR 0008 is that this capability genuinely does involve a
**real state change**: a consultation row. It is the case the boundary was reserved for.

The decisive counter-argument is what actually got built. The agent's tools are Care's **own domain
reads**, and the one write is **not a tool at all**: the model produces a *proposal*, a human
confirms it, and the server executes the booking through the existing booking service. Extracting the
module would therefore mean re-exposing discovery, schedules and booking over a new `/internal`
surface, and re-implementing eligibility, timezone and overlap semantics on the far side — a second
place for the platform's most contended invariant (a doctor is never double-booked) to drift.

## Decision

**The Phase-2d booking agent is built as a sub-module inside care-service** (`src/app/ai/agent/`,
plus a second method on the existing provider seam, `LlmClient.createWithTools`). Service-side design
is care-service's [ADR 0015](../../vcare-care-api/docs/adr/0015-booking-agent-tool-calling.md); the
boundary-relevant guarantees are:

- **The platform landscape is unchanged.** No new node, no new service-to-service edge, **no new
  `/internal` surface**, and Identity is untouched. The agent authenticates the acting patient from
  the same user JWT every Care endpoint already validates.
- **No new owned data.** The module adds **no table and no migration**. Its state is Redis-only
  (30-minute conversations, 10-minute offers) and its durable record is two append-only actions in
  Care's existing `audit_logs`. [data-ownership.md](../architecture/data-ownership.md) is unchanged.
- **The write is not the model's.** All three tools are read-only; a consultation is created only by
  a separate human-confirmation endpoint with **no LLM in its path**, calling the same
  `ConsultationsService.book()` as the manual API. Every existing booking rule — including the
  `btree_gist` non-overlap constraint — therefore governs an agent booking identically and cannot
  drift.
- **A new external dependency for Care only:** the OpenAI Responses API **with tools**, up to four
  provider calls per HTTP request. Its own kill switch (`BOOKING_AGENT_ENABLED`, default off), a loop
  bounded on both model calls and tool calls, and — unlike Phase 2b — the **shared** Phase-2a token
  budget, RPM limits and circuit breaker. Never probed by `/api/health`, so it cannot affect Care's
  readiness or the platform availability SLO.
- **The dependency edge stays one-way and tested.** The agent calls booking; **booking never calls
  the agent**, enforced by an architectural test — so a provider outage cannot reach the manual
  booking path that every patient depends on.

## Consequences

- ➕ No new deployable, no new CI pipeline, no new service-token client, and — the important one —
  **no second implementation of the booking rules**.
- ➕ The tool-calling concerns (bounded loops, server-side grounding of model-supplied identifiers,
  untrusted tool output, worst-case-turn spend reservation) are exercised in one place, behind a kill
  switch, on a surface where the model cannot write.
- ➖ **Care's Tier-1 blast radius grows for the third time**, and this time on the booking hot path's
  own module graph — mitigated only by the one-way edge and the kill switch, which are therefore
  load-bearing rather than decorative.
- ➖ **A per-request cost profile that is multi-call.** One HTTP request can be four provider calls;
  measured turns cost 4,700–6,000 tokens each. Platform AI spend is now bursty in a way the Phase-2a
  per-call model was not.
- ➖ **Phase-2a and Phase-2d share one daily token budget and one circuit breaker.** Exhausting the
  budget takes both patient-facing AI surfaces down together — a deliberate simplicity/isolation
  trade, and the first thing to revisit if agent traffic grows.
- ➖ **Both arms of the stated extraction trigger have now fired without being acted on.** The
  extraction bar has moved three times. This is the specific risk this ADR exists to make visible.
- ➖ **PRD §12's "third service" intent is now three capabilities behind reality**, and carries a
  fourth amendment note.

## The revised trigger (binding, again)

Only one arm of ADR 0008's trigger is left unfired, and it is now the whole of it:

> A capability requiring **Care's own data** inside a retrieval or generation loop — **help RAG** over
> `help_articles`, or **pre-consult summary** over medical records.

Plus one new arm this module creates:

> **This module growing** — a second agent, the deferred reschedule/cancel/no-show tools, or an
> orchestration layer over several agents. The base flow was affordable because it reused one
> existing write; a fleet of agents mutating consultations is the AI service by another name.

## Alternatives considered

- **Build the AI & Retrieval service now, as ADR 0007 and ADR 0008 both said we would.** Correct
  destination, and the argument for waiting is weaker here than it was for ICD-10 — this capability
  does change state. What tipped it: the state change is executed by Care's existing booking service
  on a human confirmation, so extraction would buy a network hop and a duplicated rule set rather
  than an isolation boundary.
- **Let the model call a `book_consultation` tool.** Rejected platform-side as well as
  service-side: it would make a prompt injection in doctor-authored text sufficient to create a real
  appointment on a Tier-1 service.
- **Read-only tools with the client re-booking through the public API.** Rejected as incomplete —
  nothing would tie the client's booking request to the terms the patient agreed to.
- **Its own token budget and breaker** (the Phase-2b pattern). Rejected during the build in favour of
  reusing Phase-2a's; recorded above as a cost, not as a win.
