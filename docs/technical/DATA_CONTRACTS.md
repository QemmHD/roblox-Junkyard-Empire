# Canonical Data Contracts

Status: **Owner-approved Phase 0 baseline, deliberately evolved through the custody recovery lease foundation on August 22, 2026.** PlayerProfile remains schema v1; VehicleRecord, PartRecord, RecoveryResult, and StartupRecoveryReport are schema v2; provenance events, custody write sets, custody journal entries, custody recovery outcomes, custody snapshots, quarantine records, recovery lease records, and recovery cursor records are schema v1. VehicleRecord and PartRecord did not change in this slice, so no saved-record migration was required.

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

Transaction requests and records are closed at the top level. A validated stored transaction can be hydrated with a status-compatible outcome. Pending carries no outcome; Committed carries success; Rejected/Failed carries the exact failure code. A recoverable Pending/Failed custody transaction may advance to Committed only after the reconstructed request fingerprint and server recovery evidence match. Terminal records otherwise cannot be rewritten.

## Persistence boundary

Gameplay services will depend on an adapter contract exposing session acquisition/release, load, and save. Load/save require the active session ID so a caller cannot write merely because some server holds a lock. The current `MemoryPersistenceAdapter` exists only for deterministic development tests. `FeatureFlags.Persistence` remains false and no DataStore API is called.

The foundation persistence contract now exposes session acquisition/heartbeat/release, profile load/save, separate vehicle and part load/save, and transaction append/read. The current memory implementations are server-lifetime test storage, not claims of cross-session persistence. Real DataStore retries, autosave, shutdown save, stale-lock takeover, backup inspection, and production recovery are deliberately deferred to the later persistence implementation phase.

The memory transaction store accepts exact replay, Pending-to-terminal progression, and a narrowly recoverable Failed-to-Committed transition. Transaction identity, related items, balance projection, and monotonic completion time remain fixed during reconciliation.

## Definitions

VehicleDefinition and PartDefinition schema v1 are immutable content contracts. They carry content version separately from instance schema version. Validators reject invalid/duplicate IDs, impossible years, negative values, impossible float ranges, broken slot references, category mismatches, unsupported originality, and matching-number claims on ineligible components.

WreckPoolDefinition schema v1 is server-only and immutable. It stores pool ID/version, localization reference, access tier, earned-currency cost, family/trim weights, condition/part curves, originality/history weights, missing/severe-damage/rare-component tendencies, reward constraints, guarantee hooks, and simulation gates. Production calculations reference IDs, never display strings.

## RecoveryResult

RecoveryResult schema v2 is the immutable award snapshot created before any future reveal or crane presentation. It links audit/transaction ID, player, pool ID/version, generation seed, selected vehicle/configuration, an owned InTransit VehicleRecord, installed PartRecords, complete genesis provenance event bodies, permanent float/mechanical/originality/history facts, separated rarity metadata, preliminary planning value, guarantee state before/after, and timestamp. Presentation close, skip, disconnect, or retry cannot mutate or reroll this snapshot.

Every generated vehicle and part has exactly one creation event at award time. Record history IDs, event bodies, source/region, related vehicle, owner, timestamp, and recovery audit must agree before the result validates.

Starter recovery costs and preliminary/quick-sell values are development planning metadata, not a production economy or persistence claim.

## ProvenanceEvent

ProvenanceEvent schema v1 is an append-only historical fact for one vehicle or part. It carries a unique history UUID, fixed event definition, sequence, previous-event ID, idempotency operation, server-resolved actor, before/after custody, server timestamps, and closed context. Current event definitions cover creation, first discovery, and ownership transfer.

A valid chain begins with creation, preserves entity identity, uses unique event IDs, remains time ordered, and carries owner continuity. The memory ledger exposes no rewrite/delete operation. A later persistent adapter must store an event and its projected record atomically; this build does not claim cross-session durability.

## Atomic custody bundle

Vehicle custody and installed-part custody form one schema-v1 CustodyWriteSet. The transaction request stores vehicle ID, current/destination owner, and a server-resolved set of every installed part ID in its fingerprint. The closed write set stores all corresponding schema-v1 ownership events and schema-v2 record projections; a cross-record validator proves links, owner consistency, cleared locks, and exact bundle membership before any in-memory ledger state changes.

The bundle rejects missing, duplicate, unrelated, stale, locked-by-another-operation, terminal-state, or immutable-identity-substituted records. A matching operation lock is released only in the successful projected result. This remains memory-only infrastructure; it is not a real sale, escrow, or persistence implementation.

## CustodyJournalEntry

CustodyJournalEntry schema v1 is a closed write-ahead envelope around one complete CustodyWriteSet. It stores operation identity, Pending/Committed status, the exact write set, stage timestamp, and an optional commit timestamp. The operation ID and embedded write-set operation must match; staging cannot predate write-set preparation; a Pending entry has no commit timestamp; a Committed entry has a monotonic commit timestamp.

The memory adapter requires the exact expected write set to acknowledge a commit and returns frozen copies. Exact retries replay; changed payload reuse conflicts. Pending and committed entries can hydrate a fresh baseline ledger, while partial or divergent ledger state fails before mutation. This is a server-lifetime test contract, not DataStore durability.

## CustodyRecoveryOutcome

CustodyRecoveryOutcome schema v1 is the closed successful evidence returned after a journal entry has been applied or exactly replayed and acknowledged. It links the operation, Committed status, exact CustodyWriteSet, and explicit ledger/journal replay booleans. The operation and embedded write set must match. It is used only by server-side transaction reconciliation and is never a client projection.

## CustodySnapshot

CustodySnapshot schema v1 is a closed server-startup input containing an operation ID, the complete baseline RecoveryResult, the exact Pending/Committed CustodyJournalEntry, its exact TransactionRecord, and a monotonic capture time. It is intentionally bounded to 64 installed parts and 64 memory snapshots in this development adapter.

The validator independently rebuilds the post-transfer vehicle and every post-transfer installed part from the baseline record plus its ownership event. The rebuilt records must byte-canonically match the journal projections, including permanent float, wear identity, mechanical health, originality, matching identity, slots, histories, timestamps, owner count, and cleared matching operation lock. The transaction actor, vehicle, definitions, related fields, status, and canonical request fingerprint must match the same write set, with no currency projection.

Pending transactions may pair with Pending or Committed journals. Recoverable Failed transactions are limited to persistence unavailability, or `RECOVERY_REQUIRED` with a Committed journal. A Committed transaction requires a Committed journal. Rejected or unrelated Failed transactions cannot be elevated through a snapshot.

The memory repository never replaces a different snapshot under an existing operation ID. It returns deep-frozen copies and exact replays only. This contract does not claim DataStore durability or authorize a client projection.

## StartupRecoveryReport and QuarantineRecord

StartupRecoveryReport schema v2 is a closed, server-only summary of one bounded explicit planner run. It stores a unique run operation ID, positive lease epoch, monotonic start/completion timestamps, completion-clock degradation and cancellation state, configured operation budget, operation-ID cursor before/after, listed/considered/attempted/recovered/replayed/deferred/quarantined/skipped/remaining counts, and a sorted entry for each considered snapshot operation. Counts must exactly recompute from entries. A non-cancelled report must account for the complete bounded window; a cancelled report may contain only the operations completed before cooperative cancellation was observed.

Entry states are `Recovered`, `Replayed`, `Deferred`, or `Quarantined`. Success entries cannot carry a failure. Deferred entries must represent a real attempt and a known failure. A Quarantined entry may represent the attempt that entered quarantine or a later run that deliberately skipped the stored quarantine record.

QuarantineRecord schema v1 stores only operation ID, attempt count, known failure code/message key, and quarantine timestamp. It contains no vehicle, part, float, ownership, balance, or player-facing data. The memory planner exposes a sorted deep-frozen view and no clear/delete API.

RecoveryLeaseRecord schema v1 contains only the server-generated run ID, positive monotonic epoch, acquisition time, and optional cancellation-request time. RecoveryCursorRecord schema v1 contains the epoch, next operation ID, last completed operation ID, and update time. The initial cursor is epoch zero and cannot claim progress. Both contracts reject unknown fields and return frozen copies; neither is a client projection or durable persistence claim.

## InspectionProgress and InspectionView

InspectionProgress schema v1 is a player/vehicle/recovery-audit record containing only earned fact IDs, completed semantic action IDs, revision, and timestamps. The revision must equal the completed-action count, every completed action must satisfy its configured prerequisites, and its revealed facts must exactly match completed actions. The current implementation is server-lifetime memory only.

InspectionView schema v1 is a derived, immutable projection rather than an authoritative saved item. It includes ordered unknown facts, available/locked actions, and only the currently earned vehicle/part fields. Server generation seed, guarantee state, exact internal valuation, quick-sell value, recovery cost, and undiscovered collector facts never enter the view.

CollectorFloatMetrics schema v1 derives exact definition bounds, allowed range, distance from minimum, normalized float, 0-100 range percentile, absolute condition band, and an explicitly heuristic range-position rarity band. It never mutates or rounds the PartRecord's permanent `originalFloat`.

## Transaction records

TransactionRecord schema v1 stores operation identity, intent/transaction definitions, actor, canonical request fingerprint, Pending/Committed/Rejected/Failed status, timestamps, safe result code, related unique items, and optional balance arithmetic. Identical retries return the cached outcome without rerunning settlement; a reused operation ID with different intent data is a conflict.
