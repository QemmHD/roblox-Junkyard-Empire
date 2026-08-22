# Canonical Data Contracts

Status: **Owner-approved Phase 0 baseline, deliberately evolved through the Phase 2 probability foundation on August 22, 2026.** PlayerProfile remains schema v1; VehicleRecord and PartRecord remain schema v2; transaction, definition, wreck-pool, salvage-guarantee, and recovery-result records begin at schema v1. Existing record schemas did not change in Phase 2, so no new migration was required.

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

Master Phase 1 adds a deterministic vehicle-history seed, immutable serial, source region, original/current color, matching-number potential, bounded removed-part history, restoration history/state, market summary, provenance discovery fields, and operation lock. Candidate custody remains user ID `1`; player ownership still uses the canonical state machine. The v1→v2 migration adds safe deterministic defaults without mutating its source input.

## PartRecord

A unique part has its own UUID and definition reference, permanent `originalFloat`, permanent wear and wear-pattern seeds, separate mechanical health, originality class, matching-number fact, original-vehicle identity, restoration/discovery/provenance summaries, market summary, valuation timestamp, operation lock, and explicit location. Compatibility lives in shared definitions rather than being duplicated into every saved instance. Installed parts require both a vehicle UUID and slot definition ID; inventory/pending parts cannot retain installation references.

`originalFloat`, wear seeds, definition identity, originality, matching-number facts, original vehicle/serial, and creation timestamp are immutable through both the domain mutation validator and persistence adapter. Restoration may change mechanical health, visual quality, state, and history without changing collector identity.

## Transaction boundary

Every future important mutation enters through a server transaction request containing an operation UUID, transaction and intent definition IDs, server-resolved actor, server timestamp, and bounded payload. The boundary performs validation, replay protection, authorization, preconditions, safe handler execution, and result hooks. It does not currently mutate economy or persistence.

## Persistence boundary

Gameplay services will depend on an adapter contract exposing session acquisition/release, load, and save. Load/save require the active session ID so a caller cannot write merely because some server holds a lock. The current `MemoryPersistenceAdapter` exists only for deterministic development tests. `FeatureFlags.Persistence` remains false and no DataStore API is called.

The foundation persistence contract now exposes session acquisition/heartbeat/release, profile load/save, separate vehicle and part load/save, and transaction append/read. The current memory implementations are server-lifetime test storage, not claims of cross-session persistence. Real DataStore retries, autosave, shutdown save, stale-lock takeover, backup inspection, and production recovery are deliberately deferred to the later persistence implementation phase.

## Definitions

VehicleDefinition and PartDefinition schema v1 are immutable content contracts. They carry content version separately from instance schema version. Validators reject invalid/duplicate IDs, impossible years, negative values, impossible float ranges, broken slot references, category mismatches, unsupported originality, and matching-number claims on ineligible components.

WreckPoolDefinition schema v1 is server-only and immutable. It stores pool ID/version, localization reference, access tier, earned-currency cost, family/trim weights, condition/part curves, originality/history weights, missing/severe-damage/rare-component tendencies, reward constraints, guarantee hooks, and simulation gates. Production calculations reference IDs, never display strings.

## RecoveryResult

RecoveryResult schema v1 is the immutable award snapshot created before any future reveal or crane presentation. It links audit/transaction ID, player, pool ID/version, generation seed, selected vehicle/configuration, an owned InTransit VehicleRecord, installed PartRecords, permanent float/mechanical/originality/history facts, separated rarity metadata, preliminary planning value, guarantee state before/after, and timestamp. Presentation close, skip, disconnect, or retry cannot mutate or reroll this snapshot.

Starter recovery costs and preliminary/quick-sell values are development planning metadata, not a production economy or persistence claim.

## InspectionProgress and InspectionView

InspectionProgress schema v1 is a player/vehicle/recovery-audit record containing only earned fact IDs, completed semantic action IDs, revision, and timestamps. The revision must equal the completed-action count, every completed action must satisfy its configured prerequisites, and its revealed facts must exactly match completed actions. The current implementation is server-lifetime memory only.

InspectionView schema v1 is a derived, immutable projection rather than an authoritative saved item. It includes ordered unknown facts, available/locked actions, and only the currently earned vehicle/part fields. Server generation seed, guarantee state, exact internal valuation, quick-sell value, recovery cost, and undiscovered collector facts never enter the view.

CollectorFloatMetrics schema v1 derives exact definition bounds, allowed range, distance from minimum, normalized float, 0-100 range percentile, absolute condition band, and an explicitly heuristic range-position rarity band. It never mutates or rounds the PartRecord's permanent `originalFloat`.

## Transaction records

TransactionRecord schema v1 stores operation identity, intent/transaction definitions, actor, canonical request fingerprint, Pending/Committed/Rejected/Failed status, timestamps, safe result code, related unique items, and optional balance arithmetic. Identical retries return the cached outcome without rerunning settlement; a reused operation ID with different intent data is a conflict.
