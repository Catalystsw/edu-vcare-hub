---
title: vcare Platform Data-Ownership Map
owner: platform-team
service: vcare-platform
status: stable
last_verified: 2026-08-02
tags: [architecture, data-ownership, boundaries]
related: [landscape, glossary]
---

# Data-Ownership Map

The single-writer rule for the whole platform: **exactly one service owns (writes) each table.**
Everyone else reads it via that service's API — never its database. This is what keeps the split a
real two-service architecture and not a distributed monolith sharing a schema.

| Data domain | Tables | Owner (single writer) | Others access via |
|---|---|---|---|
| Accounts & credentials | `users` | identity-service | `GET /internal/users?ids=`; JWT claims |
| Sessions / token rotation | `refresh_tokens` | identity-service | (internal only; revoked on suspension) |
| Password reset | `password_resets` | identity-service | (internal only) |
| Email verification | `email_verifications` | identity-service | (internal only) |
| Account-status audit | `user_status_events` | identity-service | (internal only; append-only trail of status transitions) |
| Doctor profiles & vetting | `doctor_profiles`, `verification_documents` | care-service | care-service API |
| Specialties | `specialties`, `doctor_specialties` | care-service | care-service API |
| Availability | `working_hours`, `schedule_exceptions`, `consultation_types` | care-service | care-service API |
| Consultations | `consultations` | care-service | care-service API |
| Patients & clinical data | `patient_profiles`, `medical_records`, `medical_record_amendments`, `record_attachments` | care-service | care-service API |
| Help content | `help_articles` | care-service | care-service API |
| Care audit trail | `audit_logs` | care-service | care-service API |
| AI spend & outcomes (Phase 2a) | `ai_inferences` | care-service | care-service API (own history only) |
| ICD-10 reference catalog (Phase 2b) | `icd10_codes` | care-service | care-service API (read-only search) |

**Phase 2d (the booking agent) added no owned data.** It has no table and no migration: conversations
and booking offers live only in Care's Redis (30 min / 10 min TTLs) and its durable record is two
append-only actions in Care's existing `audit_logs`. A consultation booked through the agent is an
ordinary `consultations` row — same table, same writer, same rules (hub
[ADR 0009](../adr/0009-phase-2d-booking-agent-inside-care.md)).

Identity owns **who a user is** (account, role, status, credentials). Care owns **the medical
marketplace** and holds only `user_id` **references** to Identity — never a copy of the user's name,
email, or contact details.

## Rules
1. **One writer per row.** If both services want to write the same data, the boundary is wrong.
   Account `status` is written only by Identity — Care requests the change via
   `PATCH /internal/users/:id/status`, it does not write a status column of its own.
2. **No cross-service DB reads.** There is no shared database and no cross-database join. Care
   **must not** join its `doctor_profiles` against an Identity `users` table.
3. **Name/contact live in Identity.** Care fetches display names on demand via
   `GET /internal/users?ids=` (batched, short-TTL cache) — it does not persist them. If Identity is
   down, the name falls back but the marketplace still works (landscape Case 2).
4. **Borrowed data is not stored long-term.** A hydrated name is a cache entry with a TTL, not a
   column. `user_id` is the only durable link Care keeps.

## Aggregated from
Each service declares what it owns in its own `docs/` (data-model / data-ownership); this map is the
platform-wide roll-up, kept in sync as tables are added.
