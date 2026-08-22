# Junkyard Empire

AI-assisted, owner-directed Roblox production for a solo-first vehicle discovery, restoration, and business game.

## Current phase

Phase 0 - Foundation and Project Control (external ownership verification pending).

The current Roblox place is development-only. The private GitHub remote, approved contracts, deterministic source mapping, first-loop analytics dictionary, persistence abstraction, structured errors, and startup validation are established. Phase 1 gameplay remains blocked only on the explicit owner-account and Roblox Community/Group ownership verification recorded in the Phase 0 checklist.

## Source of truth

The master product and production specification is *Junkyard Empire - Complete AI Production Blueprint*, version 1.0, dated August 22, 2026. If implementation conflicts with that blueprint, the conflict must be raised before changing the design.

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
