# Junkyard Empire

AI-assisted, owner-directed Roblox production for a solo-first vehicle discovery, restoration, and business game.

## Current phase

Independent Collector Discovery Foundation (draft, based on validated Phase 2).

All 623 validated checks through Phase 2 remain preserved. This isolated branch adds a server-owned inspection progression graph, exact definition-relative collector-float metrics, idempotent owner-authorized memory progress, and a client-safe projection layer that reveals only earned facts. `CollectorDiscoveryInfrastructure` is enabled for domain validation while the active `Inspection` and `RemoteEndpoints` flags remain false. There is no player-facing UI, remote, map, real persistence, live economy, commerce, or production publish.

The separate player-facing crane recovery work remains safely isolated in draft PR #5 and is not part of this branch. It still requires the owner's personal Studio playtest before merge.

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
