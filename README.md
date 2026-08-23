# Junkyard Empire

AI-assisted, owner-directed Roblox production for a solo-first vehicle discovery, restoration, and business game.

## Current phase

Recovery, Discovery, and Part Removal Integration (controlled draft branch).

This branch combines the validated PR #16 recovery-to-discovery domain slice and PR #17 atomic part-removal foundation, then connects them through one active server-memory loop: committed recovery, unique wreck/parts, authoritative delivery to `Stored`, progressive discovery, provenance, and exact part movement into owned storage. It adds no player-facing UI, remote, map, real persistence, live economy, commerce, or production publish. Active gameplay, `RemoteEndpoints`, and `Persistence` remain false.

The player-facing crane and interface branches remain safely isolated and still require the owner's personal Studio and iPhone review before merge. The connected server gate passes 1,392/1,392 Studio checks across 13,192 lines of Luau; this branch does not replace or silently merge the owner-gated presentation work.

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
