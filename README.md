# Junkyard Empire

AI-assisted, owner-directed Roblox production for a solo-first vehicle discovery, restoration, and business game.

## Current phase

Independent Custody State Hydration Foundation (draft, stacked on the validated custody-journal branch).

All 1,024 checks from the custody-journal branch remain preserved. This isolated branch adds authoritative transaction hydration, read-only journal/fingerprint preflight, evidence-gated Pending/Failed reconciliation, and exact replay after full-bundle recovery. The complete real local-file Studio gate passes 1,121/1,121. `CustodyStateHydrationInfrastructure` is enabled for domain validation while active gameplay, `RemoteEndpoints`, and `Persistence` remain false. There is no new player-facing UI, remote, map, DataStore, live economy, commerce, or production publish.

The separate player-facing crane recovery work in draft PR #5 and interface/model polish in draft PR #7 remain safely isolated from this branch. They still require the owner's personal Studio playtest before merge.

## Source of truth

The baseline product and production specification is *Junkyard Empire - Complete AI Production Blueprint*, version 1.0, dated August 22, 2026. The owner-issued `Junkyard Empire - Master Implementation Prompt` of August 22, 2026 supersedes its phase numbering and acquisition direction where the two conflict; the versioned decision is recorded in `docs/product/MASTER_IMPLEMENTATION_ORDER.md`.

## Repository map

- `docs/product/` - locked product decisions and scope boundaries
- `docs/production/` - phase gates and player-test criteria
- `docs/technical/` - runtime architecture, risks, security, and data contracts
- `src/shared/` - replicated definitions, types, validation, and utilities
- `src/server/` - server-owned runtime logic
- `tests/` - deterministic and runtime test specifications
- `builds/release-manifests/` - versioned release evidence

## Development rules

- Server owns money, ownership, values, generation, rewards, and irreversible outcomes.
- Changes are small, reversible, tested in Studio, and reviewed against mobile constraints.
- No production publish, monetization pricing, live-data migration, or destructive asset operation occurs without explicit owner approval.
- No real vehicle branding or unreviewed third-party assets enter the project.
