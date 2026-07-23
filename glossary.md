---
title: vcare Glossary (Ubiquitous Language)
owner: platform-team
service: vcare-platform
status: stable
last_verified: 2026-07-23
tags: [glossary, ubiquitous-language, terminology]
related: [data-ownership]
---

# Glossary — Ubiquitous Language

One definition per term, shared by every service, human, and AI agent. If code, docs, and
conversation all use these words the same way, cross-service reasoning stays consistent. Add a term
here **before** it spreads with three different meanings.

| Term | Definition | Owned by |
|---|---|---|
| **Patient** | An account with the `patient` role that books and attends consultations and owns its medical records. Identity holds the account; Care holds the `patient_profiles` row. | identity-service (account) / care-service (profile) |
| **Doctor** | An account with the `doctor` role that offers consultations. Care holds the `doctor_profiles` row and vetting; the account and role live in Identity. | identity-service (account) / care-service (profile) |
| **Admin** | An account with the `admin` role that approves/rejects doctor verification and suspends accounts. Drives integration Cases 1 and 3. | identity-service |
| **Consultation** | A booked appointment between a patient and a doctor for a given consultation type at a specific time; has a lifecycle. Stored in `consultations`. | care-service |
| **Consultation type** | A named offering a doctor provides (e.g. duration + price + modality). Booking is always *of a consultation type*. | care-service |
| **Slot** | A bookable time opening. **Computed** from `working_hours` minus `schedule_exceptions` minus existing consultations — **never stored** as a table. | care-service (derived) |
| **Working hours** | A doctor's recurring weekly availability template (`working_hours`). Input to slot computation. | care-service |
| **Schedule exception** | A one-off override to working hours (day off, extra session) in `schedule_exceptions`. Subtracts from / adds to computed slots. | care-service |
| **Verification** | The admin review of a doctor's `verification_documents`. On approval Care records the decision and calls Identity to set the account `active`; on rejection, `rejected` (integration Case 1). | care-service (decision) / identity-service (status) |
| **Suspension** | Forcing an account out of service: Care stops future bookings + flags upcoming consultations, then sets Identity status `suspended`, which revokes all refresh tokens so live sessions die (integration Case 3, must-not-degrade). | care-service (bookings) / identity-service (status + tokens) |
| **Medical record** | A clinical note attached to a patient (`medical_records`), optionally with `record_attachments`. | care-service |
| **Amendment** | A correction to an existing medical record kept as an appended, auditable change (records are not silently overwritten). | care-service |
| **Service token** | A short-lived, scoped bearer token Care obtains from Identity by exchanging `SERVICE_CLIENT_ID`/`SECRET` (client credentials). Used on `/internal/*` calls. Not a user token. | identity-service |
| **Access token** | A short-lived JWT carrying `user_id`/`role`/`status`, validated **locally** by Care with the shared public key. | identity-service |
| **Refresh token** | A rotating, longer-lived token used to mint new access tokens; stored in `refresh_tokens` and revoked wholesale on suspension. | identity-service |
| **Idempotency key** | A caller-supplied key that makes a repeated state-changing request a no-op — critical for booking and for retried internal status calls. | platform |
| **Tier** | A service's criticality: **Tier 1** is on the synchronous critical path (both vcare services). Describes criticality, not coupling. | platform |
| **Spoke** | A service repo that owns its docs (`vcare-identity-api`, `vcare-care-api`). | platform |
| **Hub** | This repo — the aggregated cross-service view. | platform |
| **ICD-10** *(Phase-2)* | Standard diagnosis-coding vocabulary the future AI service will attach to consultations/records. Not used yet. | future AI service |
| **Red-flag escalation** *(Phase-2)* | The future AI service detecting a high-risk symptom pattern and routing it for urgent human review. Not built yet. | future AI service |

## Deliberate distinctions
- **Account vs Profile** — Identity owns the *account* (credentials, role, status); Care owns the
  *profile* (doctor vetting, patient clinical data). A doctor is one account (Identity) plus one
  `doctor_profiles` row (Care) linked by `user_id`. Keeping these separate is why name/contact are
  fetched, never copied.
- **Slot vs Working hours** — working hours are stored *input*; a slot is *computed output*. Never
  add a `slots` table — it would drift from the exceptions and existing bookings that define it.
- **Case 2 vs Case 3** — both call Identity synchronously over the same internal channel, but Case 2
  may degrade (a missing name is cosmetic) and Case 3 must not (a live suspended account is unsafe).
