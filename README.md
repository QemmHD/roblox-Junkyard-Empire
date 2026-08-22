# Junkyard Empire

AI-assisted, owner-directed Roblox production for a solo-first vehicle discovery, restoration, and business game.

## Current phase

Phase 2 - Wreck Pools and Recovery Probability Foundation.

Phase 0, the bounded core-domain prototype, and all 481 Master Phase 1 checks remain preserved. The current controlled branch adds server-only recovery pool definitions, deterministic weighted selection and float curves, compatible part blueprints, independent rarity/condition/history axes, immutable recovery results, explicit salvage-guarantee state, preliminary valuation, replay-safe development-memory recovery commits, and gated simulation tooling. `WreckProbabilityInfrastructure` is the only new active flag. Acquisition gameplay remains disabled: no terminal, reveal, crane, client UI, remotes, map, real persistence, live economy, analytics sink, commerce, or multiplayer system runs in this build.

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
