---
title: "ADR 0008: Phase-2b vector store (ICD-10 embeddings) ships inside care-service"
owner: platform-team
service: vcare-platform
status: accepted
date: 2026-07-31
last_verified: 2026-07-31
tags: [adr, decision, ai, embeddings, pgvector, icd10, phase-2, boundaries, platform]
related: [prd, landscape, data-ownership, adr-0001, adr-0004, adr-0007]
---

# ADR 0008 — Phase-2b vector store (ICD-10 embeddings) ships **inside** care-service

- **Status:** Accepted
- **Date:** 2026-07-31
- **Deciders:** platform-team + the project owner

## Context

Hub [ADR 0007](./0007-phase-2a-ai-inside-care.md) accepted Phase-2a complaint parsing inside
care-service, and closed with an explicit condition:

> **PRD §12 keeps its intent** — … the first of them that needs a vector store or tool calling is the
> trigger to extract the Phase-2a module along the path in ADR 0010.

Phase 2b is **Diagnosis → ICD-10 (Embeddings)**. It needs a vector store. **The trigger fired.**

This ADR records that the platform chose **not to act on it**, and why — because a deferral that is
not written down becomes an architecture nobody decided on.

What Phase 2b actually needs: the `vector` Postgres extension, one ~98k-row reference table with a
`halfvec(1536)` column and an HNSW index, one embeddings call, and one read endpoint. It needs no
tool calling, no agent loop, no corpus of Care-owned documents, and no new cross-service contract.

The decisive property is **whose data it is**: the corpus is the CDC's public-domain ICD-10-CM
release. It contains no Care data, no patient data, and no clinical data. Standing up a third repo,
deployment, CI, service-token client and `/internal` consumer — in order to serve a read-only lookup
over a static public file — would exercise none of the reasons the service boundary exists.

## Decision

**Phase-2b ICD-10 semantic search is built as a sub-module inside care-service**
(`src/app/ai/icd10/`, plus `src/lib/llm-client/embeddings.ts`), with **pgvector in Care's own
database**. Service-side design and constraints are care-service's
[ADR 0013](../../vcare-care-api/docs/adr/0013-vector-store-inside-care.md); the boundary-relevant
guarantees are:

- **The platform landscape is unchanged.** No new node, no new service-to-service edge, no new
  `/internal` surface. Identity is untouched.
- **Care owns one new table, `icd10_codes`** — a public reference catalog, not clinical and not
  patient data, written only by an operator job and reconstructible from a public URL in ~15 minutes.
  Care's single-writer position in [data-ownership.md](../architecture/data-ownership.md) is
  unaffected, and **no foreign key** ties it to `medical_records`.
- **A new external dependency for Care only:** the OpenAI Embeddings API. It has its **own** kill
  switch (`ICD10_SEARCH_ENABLED`, default off), its **own** token budget with a fail-closed guard,
  and its **own** circuit breaker — all separate from Phase-2a's, so the two AI surfaces fail
  independently. It is **never probed by `/api/health`**, so it cannot affect Care's readiness or the
  platform availability SLO.
- **The dependency edge stays one-way and tested.** Nothing in Care depends on the module; `records`
  in particular does not call it, so no clinical write path acquires a third-party dependency.
- **A new infrastructure requirement:** Care's PostgreSQL must ship **pgvector ≥ 0.7**
  (`pgvector/pgvector:pg16`). This is the one change that reaches beyond application code, and it is
  Care-only — Identity's database is unaffected.

## Consequences

- ➕ No new deployable, no new CI pipeline, no new service-token client for a read-only lookup over
  public data.
- ➕ The retrieval concerns (chunking, quantization, ANN indexing, cache keying by model+dimensions)
  are exercised in one place, behind kill switches, before any capability that touches Care's own
  data is attempted.
- ➖ **Care's Tier-1 blast radius grows for the second time.** It now carries a vector extension,
  ~520 MiB of index and vectors, and a per-token cost profile across two surfaces.
- ➖ **A stated extraction trigger has now fired once without being acted on.** Each deferral makes
  the next easier. This is the specific risk this ADR exists to make visible.
- ➖ **PRD §12's "third service" intent is now two capabilities behind reality.** It carries a second
  amendment note.

## The revised trigger (binding)

The trigger is no longer "a vector store". It is now:

1. a capability requiring **Care's own data** in the vector store — **help RAG** over
   `help_articles`, or **pre-consult summary** over medical records; **or**
2. **tool calling with real state changes** — the booking agent.

Either one means the AI service would need a live, privileged read/write path into Care's records
rather than a static public file. That is the boundary Phase 2a and 2b never crossed, and it is where
extraction stops being optional.

## Alternatives considered

- **Build the AI & Retrieval service now, as ADR 0007 said we would.** Correct destination; the
  argument for waiting is that this capability carries no Care data and no state change. Deferred,
  not rejected — with the sharpened trigger above.
- **A managed vector database.** Rejected for a static 98k-row public catalog: a second datastore,
  failure domain and bill to replace one Postgres index.
- **Keyword search only (no embeddings).** Rejected as the primary mechanism — it cannot bridge
  "heart attack" to "myocardial infarction", which is the entire product problem.
