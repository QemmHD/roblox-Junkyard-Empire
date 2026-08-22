# Junkyard Empire

AI-assisted, owner-directed Roblox production for a solo-first vehicle discovery, restoration, and business game.

## Current phase

Phase 3 - Player-Facing Crane Recovery Vertical Slice with isolated phone-safe interface polish.

The validated Phase 2 probability engine remains the sole authority for recovery results. The controlled Phase 3 branch adds a runtime-only industrial test yard, physical crane terminal, transparent source selection, committed-result reel, controlled gantry delivery, temporary fictional visual proxies, Store/Quick Sell disposition, one visible storage upgrade, restrained audio/VFX, and keyboard/mouse, touch, and controller UI support. Build `0.5.2-phase-3-winning-interface-polish` adds Core UI safe-area handling, deterministic phone layouts, state-specific choice/reveal screens, a model-first disposition, stronger temporary 3D wreck presentation, and clearer transaction feedback without changing the recovery result, transaction, remote, or persistence boundaries. The Studio gate now passes 789/789 checks.

This is still a development-memory prototype: no production persistence, commerce, paid randomness, restoration, trading, auctions, final vehicle catalog, live analytics dispatch, or production publish is authorized. Draft PR #14 is stacked on draft PR #7 and draft PR #5; all remain unmerged. Phase 3 remains blocked on the owner's subjective playtest and explicit Merge verdict.

Validation evidence is in `docs/production/PHASE_3_CRANE_VERTICAL_SLICE_REPORT.md`, `docs/production/PHASE_3_INTERFACE_MODEL_POLISH_REPORT.md`, and `docs/production/PHASE_3_WINNING_INTERFACE_POLISH_REPORT.md`. The required personal tests are `docs/production/PHASE_3_OWNER_PLAYTEST.md` and `docs/production/PHASE_3_WINNING_INTERFACE_POLISH_OWNER_REVIEW.md`.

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
