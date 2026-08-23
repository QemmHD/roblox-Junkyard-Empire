# Junkyard Empire

AI-assisted, owner-directed Roblox production for a solo-first vehicle discovery, restoration, and business game.

## Current phase

Independent Part Removal Foundation (draft, stacked on the validated atomic-custody branch).

All 942 checks from the atomic-custody branch remain preserved. This isolated branch moves one exact discovered `ItemInstance` from an owned vehicle slot into abstract player part storage through a two-record atomic write set. It clears the vehicle installation link, changes the same part's location, appends paired provenance evidence, preserves permanent collector identity, and returns a closed client-safe receipt. `PartRemovalInfrastructure` is enabled for domain validation while active gameplay, `RemoteEndpoints`, and `Persistence` remain false. There is no new player-facing UI, remote, map, real persistence, live economy, commerce, or production publish.

The separate player-facing crane/interface work remains safely isolated and still requires the owner's personal Studio playtest before merge. Recovery-to-discovery integration also remains a separate reviewable dependency rather than being merged into this branch blindly.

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
