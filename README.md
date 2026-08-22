# Junkyard Empire

AI-assisted, owner-directed Roblox production for a solo-first vehicle discovery, restoration, and business game.

## Current phase

Phase 3 - Player-Facing Crane Recovery Vertical Slice.

The validated Phase 2 probability engine remains the sole authority for recovery results. The controlled Phase 3 branch adds a runtime-only industrial test yard, physical crane terminal, transparent source selection, committed-result reel, controlled gantry delivery, temporary fictional visual proxies, Store/Quick Sell disposition, one visible storage upgrade, restrained audio/VFX, and keyboard/mouse, touch, and controller UI support. All 623 earlier checks remain preserved and the Studio gate now passes 756/756 checks.

This is still a development-memory prototype: no production persistence, commerce, paid randomness, restoration, trading, auctions, final vehicle catalog, live analytics dispatch, or production publish is authorized. Phase 3 is technically clean but remains blocked on the owner's subjective playtest and explicit Merge verdict.

Validation evidence is in `docs/production/PHASE_3_CRANE_VERTICAL_SLICE_REPORT.md`; the required personal test is `docs/production/PHASE_3_OWNER_PLAYTEST.md`.

## Source of truth

The baseline product and production specification is *Junkyard Empire - Complete AI Production Blueprint*, version 1.0, dated August 22, 2026. The owner-issued `Junkyard Empire - Master Implementation Prompt` of August 22, 2026 supersedes its phase numbering and acquisition direction where the two conflict; the versioned decision is recorded in `docs/product/MASTER_IMPLEMENTATION_ORDER.md`.

## Repository map

- `docs/product/` - locked product decisions and scope boundaries
- `docs/production/` - phase gates and player-test criteria
- `docs/technical/` - runtime architecture, risks, security, and data contracts
- `src/shared/` - replicated definitions, types, validation, and utilities
- `src/server/` - server-owned runtime logic
- `src/client/` - untrusted input and player-facing presentation controllers
- `tests/` - deterministic and runtime test specifications
- `builds/release-manifests/` - versioned release evidence

## Development rules

- Server owns money, ownership, values, generation, rewards, and irreversible outcomes.
- Changes are small, reversible, tested in Studio, and reviewed against mobile constraints.
- No production publish, monetization pricing, live-data migration, or destructive asset operation occurs without explicit owner approval.
- No real vehicle branding or unreviewed third-party assets enter the project.
