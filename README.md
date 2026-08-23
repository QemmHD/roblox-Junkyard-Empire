# Junkyard Empire

AI-assisted, owner-directed Roblox production for a solo-first vehicle discovery, restoration, and business game.

## Current phase

Recovery-to-Discovery Integration (draft, stacked on the validated collector-discovery and provenance dependency chain).

All 787 validated checks through the provenance-ledger branch remain preserved. This isolated branch connects one immutable server-generated RecoveryResult to the exact unique vehicle/parts, genesis ledger, and progressive inspection projection. It adds fail-closed integration registration, entity locks, exact replay, collision rejection, and a strict server-only receipt while leaving `RemoteEndpoints`, active gameplay, and `Persistence` false. A real local-file Studio run passes 916/916 checks. There is no new player-facing UI, remote, map, real persistence, live economy, commerce, or production publish.

The player-facing crane recovery work in draft PR #5 and the separate responsive winning-style interface/model work remain safely isolated. They still require the owner's personal Studio and iPhone review before merge.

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
