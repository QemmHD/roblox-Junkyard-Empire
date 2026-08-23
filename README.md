# Junkyard Empire

AI-assisted, owner-directed Roblox production for a solo-first vehicle discovery, restoration, and business game.

## Current phase

Phase 3 - Crane Recovery and Collectible Loop Adapter (controlled draft branch).

This branch combines the owner-gated Phase 3 crane recovery vertical slice with the validated server loop from draft PR #18. The Phase 2 probability engine remains the sole recovery authority; the adapter must register the exact committed `RecoveryResult`, transition the same active vehicle to `Stored` at the crane delivery checkpoint, and preserve progressive inspection, unique parts, permanent floats, matching identity, provenance, and exact part removal.

The existing runtime-only yard, crane, temporary fictional proxies, interface, audio, disposition prototype, and property upgrade remain unchanged presentation dependencies from PR #5. They are not approved for merge by this integration work and still require the owner's Studio and iPhone playtest.

This remains a development-memory prototype: no production persistence, commerce, paid randomness, restoration, trading, auctions, final vehicle catalog, live analytics dispatch, or production publish is authorized. Client presentation cannot choose a wreck, part, float, matching status, owner, value, or delivery result.

Current checkpoint: the connected disposable Studio build passes 1,640/1,640 server checks with zero unexpected warnings/errors. See `docs/technical/CRANE_RECOVERY_LOOP_ADAPTER.md` and `docs/production/CRANE_RECOVERY_LOOP_ADAPTER_REPORT.md` for the exact boundary, evidence, and remaining owner gates.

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
