# Canonical Data Contracts

Status: **Owner approved as the Phase 0 baseline on August 22, 2026.** PlayerProfile, VehicleRecord, PartRecord, transaction, remote-security, analytics, and persistence changes must be deliberate, versioned, tested, and documented.

## PlayerProfile

`PlayerProfile` is a server-owned account aggregate, not a container for every domain record. It stores identity, schema/timestamps, currency balances, progression/property state, settings, entitlements, and references to vehicle and part records.

Vehicle and part records remain independent domain objects addressed through UUIDs. This keeps profile validation bounded and permits future archival, quarantine, recovery, and storage partitioning without rewriting gameplay APIs.

Schema handling has three explicit states:

- current: validate and use;
- older: return `MIGRATION_REQUIRED` before use;
- newer than the running server: return `SCHEMA_UNSUPPORTED` and fail safely.

Default creation is server-only through `PlayerProfileFactory`. No real DataStore load/save is enabled.

## VehicleRecord

A vehicle has a persistent UUID independent of its immutable content `definitionId`. The record contains version/seed/state/owner, configuration, acquisition metadata, correlated condition values, mileage, originality, part references, revealed facts, restoration/customization references, valuation, provenance/history references, and timestamps.

Display names are content/localization data and never appear as persistent identifiers.

Phase 1 candidates use the approved non-optional `ownerUserId` contract with system custody user ID `1` while in `Candidate`. Successful acquisition replaces custody with the player user ID and walks the existing state machine to `Stored`; the schema remains version 1.

## PartRecord

A unique part has its own UUID, definition/category/configuration IDs, condition/wear, optional source-vehicle association, compatibility definitions, value metadata, and an explicit location state. Installed parts require both a vehicle UUID and slot definition ID; inventory/pending parts cannot retain installation references.

## Transaction boundary

Every future important mutation enters through a server transaction request containing an operation UUID, transaction and intent definition IDs, server-resolved actor, server timestamp, and bounded payload. The boundary performs validation, replay protection, authorization, preconditions, safe handler execution, and result hooks. It does not currently mutate economy or persistence.

## Persistence boundary

Gameplay services will depend on an adapter contract exposing session acquisition/release, load, and save. Load/save require the active session ID so a caller cannot write merely because some server holds a lock. The current `MemoryPersistenceAdapter` exists only for deterministic development tests. `FeatureFlags.Persistence` remains false and no DataStore API is called.

The Phase 1 slice adds a separate validated `MemoryVehicleRepository` so the profile stores only the canonical vehicle UUID reference. Both memory abstractions are server-lifetime development storage, not claims of cross-session persistence.
