# Runtime Architecture

## Principles

Definitions, domain services, presentation, and platform adapters stay separate. Each service owns one domain and exposes a narrow API. Services exchange structured results rather than mutating one another's private tables.

## DataModel target

```text
ReplicatedStorage/Shared
  Config/
  Types/
  Definitions/
    Vehicles/
    Parts/
  Net/
  Validation/
  Util/

ServerScriptService/Server
  Bootstrap
  Services/
  Migrations/
  Adapters/
  Tests/

ServerStorage
  HiddenDefinitions/
  ServerAssets/
  AdminTools/

StarterPlayer/StarterPlayerScripts/Client
  Bootstrap
  Controllers/
  UI/
  Effects/

Workspace
  World/
  SpawnedVehicles/
  InteractionZones/
  StreamingRegions/
```

## Initial service ownership

- DataService: profile lifecycle, schema validation, session locks, migrations, and safe mode.
- VehicleService: vehicle records, instance lookup, locks, and legal state transitions.
- EconomyService: reason-coded cash/scrap transactions and balance invariants.
- AcquisitionService: candidate lifecycle, reservation, and acquisition orchestration.
- InspectionService: server-owned hidden facts and reveal authorization.
- RepairService: task prerequisites, settlement, condition/history changes, and replay protection.
- AnalyticsService: validated observability only; never rewards.
- AntiExploitService: validation, rate limiting, and suspicious-pattern sampling.

Services for inventory, market, property, contracts, purchases, LiveOps, and social systems remain interface placeholders until their phase dependencies are satisfied.

## Master Phase 1 foundation implementation

- `ContentRegistry` contains one validated vehicle family and six independently validated part definitions. Cross-reference validation proves all nine default slots resolve to compatible definitions.
- `VehicleInstanceService` and `PartInstanceService` construct schema-v2 unique records from validated definitions and server inputs. Part collector identity, original float, wear seeds, matching-number facts, and origin are immutable.
- `DeterministicRng` provides named, reproducible server streams; `IdService` provides both authoritative GUIDs and deterministic audit IDs without using client randomness.
- `SchemaMigrationService` runs explicit sequential migrations. Vehicle and part v1 fixtures migrate to v2 and validate; future or missing schema steps fail safely.
- `PersistenceContract` separates profiles, vehicles, parts, and transaction records behind session ownership and heartbeat methods. `MemoryPersistenceAdapter` implements that interface for tests only; real persistence remains disabled.
- `TransactionBoundary` records Pending → Committed/Rejected/Failed state, blocks concurrent duplicates, rejects operation-ID reuse with a different payload, and returns the cached outcome for an identical retry.
- The earlier `CoreLoopService` and `WreckGenerator` remain as regression-tested domain code, but `CoreDomainPrototype`, acquisition, inspection, economy mutation, and all presentation/platform flags are disabled. `PrototypeRuntime` exits without creating Workspace objects.

## Phase 2 probability foundation

- `WreckPoolRegistry` is server-only and contains three deeply immutable, schema-v1 pool definitions. `WreckPoolValidator` checks identity, weights, curves, probabilities, reward constraints, guarantee reachability, planning gates, and content references.
- `WeightedSelectionService` sorts by immutable entry ID and resolves only from an explicit seed/namespace. Pool version participates in the derived seed; family, trim, vehicle float, damage, parts, history, and originality use isolated streams.
- `FloatGenerationService` supports uniform, custom weighted-bucket, bimodal, and truncated-normal-like deterministic curves. Permanent part floats are mapped into each PartDefinition's `minFloat`/`maxFloat`; mechanical health remains a separate correlated result.
- `PartGenerationService` decides presence, compatible definition, originality, matching identity, permanent float/wear, mechanical health, and rare factory-variant status per physical slot. No client input enters the roll.
- `RecoveryRollService` creates a planning blueprint. `RecoveryGenerationService` materializes a schema-valid InTransit VehicleRecord plus installed PartRecords and commits them into a deeply frozen RecoveryResult. The current result contract is schema v2 because it also contains complete genesis provenance events.
- `SalvageGuaranteeService` owns explicit pool counters and auditable directives. Rare-tier guarantees filter only family/trim eligibility; history, condition, and component rarity remain independent. High-value candidate-attempt hooks exist but are not enabled in starter balance.
- `RecoveryService` is a server-only development-memory transaction facade. It resolves seed, cost, access, balance, guarantee state, duplicate protection, and replay through the existing transaction boundary. It does not expose a remote or use real persistence.
- `RecoverySimulationService` runs the same validated probability blueprint path at scale, measures distributions/economy percentiles, and fails when data-driven ranges are violated.

See `docs/technical/WRECK_POOLS_AND_RECOVERY.md` for the exact contract and Explorer layout.

## Collector discovery foundation

- `InspectionConfig` defines a validated directed acyclic progression graph. Facts must be unique, reachable, and revealed by exactly one configured action; action prerequisites must resolve and remain cycle-free.
- `InspectionService` registers only a validated committed RecoveryResult, resolves ownership server-side, owns memory-only progress, enforces prerequisites, and makes retries idempotent.
- `DiscoveryProjectionService` converts hidden authoritative records into a recursively frozen view. It never returns generation seeds, guarantee counters, settlement values, or facts that have not been earned.
- `CollectorFloatService` derives exact range-relative metrics from immutable `originalFloat` plus PartDefinition bounds. Absolute condition, range position, future population rank, and future market value remain distinct concepts.
- No runtime wiring or endpoint is active. `CollectorDiscoveryInfrastructure` enables validation only; `Inspection` and `RemoteEndpoints` remain false.

See `docs/technical/COLLECTOR_DISCOVERY_FOUNDATION.md` for the exact reveal graph, formulas, and security boundary.

## Provenance ledger foundation

- `ProvenanceEventFactory` creates a validated deterministic genesis event for every vehicle and part produced by recovery generation.
- `RecoveryResultValidator` proves every record history ID resolves to exactly one source/owner/time-consistent genesis body.
- `ProvenanceEventValidator` enforces closed fields, typed entity identity, ordered sequence/previous links, unique event IDs, timestamp order, and custody continuity.
- `ProvenanceLedgerService` atomically registers complete recovery lineage, indexes immutable history, and appends server-resolved discovery or ownership facts with exact operation replay.
- Installed parts and vehicles with installed-part references cannot use a partial transfer. A later transaction must settle the complete custody bundle atomically.
- `ProvenanceInfrastructure` enables validation only. No endpoint, real persistence, economy mutation, commerce, or player-facing runtime is active.

See `docs/technical/PROVENANCE_LEDGER_FOUNDATION.md` for the exact event and custody contracts.

## Atomic custody foundation

- `CustodyConfig` owns the reversible allowlist of vehicle states eligible for a custody settlement.
- `CustodyTransferService` validates the closed server request and routes the complete authoritative bundle through `TransactionBoundary`.
- The transaction fingerprint includes an exact set of installed part IDs; replay cannot silently substitute a different bundle.
- `CustodyWriteSetTypes` and `CustodyWriteSetValidator` define and independently validate one closed atomic persistence payload.
- `ProvenanceLedgerService` fingerprints registered immutable identity, stages all vehicle/part projections and events, validates the complete write set, reserves batch event IDs, invokes one optional atomic sink, then commits every entity.
- Missing parts, float/matching/origin substitution, stale owner/history, wrong locks/states, sink failure, capacity exhaustion, or ID collision fail before any custody change.
- No sale, economy, endpoint, persistent store, trade, auction, or runtime wiring is enabled.

See `docs/technical/ATOMIC_CUSTODY_FOUNDATION.md` for the exact transaction and bundle invariants.

## Custody journal and recovery foundation

- `CustodyJournalTypes` and `CustodyJournalValidator` define a closed Pending/Committed write-ahead entry around the exact validated custody write set.
- `MemoryCustodyJournalAdapter` provides bounded, immutable, exact-replay test storage. Commit acknowledgement requires the complete expected write set; operation identity alone is insufficient.
- `ProvenanceLedgerService` owns both journal staging and acknowledgement, preflights all recovery entities before mutation, and accepts only none-applied or fully/exactly-applied bundle states.
- `CustodyRecoveryService` can apply a pending bundle, hydrate a fresh ledger from a committed entry, finish a missing acknowledgement, or preserve a conflicted entry for intervention.
- Batch recovery records per-operation outcomes and continues across independent entries so one conflict does not starve other valid work.
- This adapter is not durable. No DataStore, cross-server/session lock, transaction reconciliation, endpoint, or economy mutation is enabled.

See `docs/technical/CUSTODY_JOURNAL_RECOVERY.md` for the write-ahead state model and recovery matrix.

## Custody state hydration foundation

- `CustodyRecoveryTypes` and `CustodyRecoveryOutcomeValidator` make successful journal recovery a closed, schema-versioned evidence contract.
- `TransactionBoundary` hydrates validated Pending or terminal records with matching outcomes, preflights reconstructed requests, and reconciles only with explicit server evidence.
- `CustodyTransferService` previews the journal, derives the exact original transaction fingerprint, verifies persisted transaction state before mutation, performs full-bundle recovery, then records Committed.
- Recovery, journal, and provenance-ledger instances must be exactly bound; split service wiring fails construction.
- Transaction record sink failure rolls back to the previous in-memory record. Start/completion clocks fail structurally, with `RECOVERY_REQUIRED` reserved for post-settlement completion failure.
- `MemoryPersistenceAdapter` permits exact replay, Pending progression, and recoverable Failed-to-Committed reconciliation while preserving identity, balance projection, and monotonic time.
- All infrastructure remains memory-only with no startup loader, DataStore, cross-server coordination, endpoint, or economy mutation.

See `docs/technical/CUSTODY_STATE_HYDRATION.md` for the restart flow and reconciliation rules.

## Custody snapshot repository foundation

- `CustodySnapshotTypes` and `CustodySnapshotValidator` define one closed restart input that binds a baseline RecoveryResult, exact custody journal entry, exact transaction record, operation, and capture time.
- Validation reconstructs every destination vehicle/part projection from baseline lineage plus the journal ownership events. Any float, mechanical, owner, slot, history, market-count, or transaction-fingerprint substitution fails.
- `MemoryCustodySnapshotRepository` is bounded, append-only per operation, deep-copy/frozen on output, and permits only exact replay.
- `MemoryCustodyJournalAdapter`, `ProvenanceLedgerService`, and `TransactionBoundary` expose read-only hydration preflights. `CustodySnapshotHydrationService` checks all three targets before applying any in-memory hydration.
- The coordinator accepts only Pending, Committed, or explicitly recoverable Failed custody transactions, requires exact journal/ledger/recovery-service wiring, and can reconcile the restored transaction through the existing authenticated recovery path.
- This is a memory-only restart contract. There is no DataStore adapter, startup scheduler, cross-server lock, player endpoint, currency settlement, inventory partition move, or production runtime wiring.

See `docs/technical/CUSTODY_SNAPSHOT_REPOSITORY.md` for the complete snapshot matrix and hydration boundary.

## Custody startup recovery planner foundation

- `MemoryCustodySnapshotRepository` exposes only a validated, sorted, deeply frozen operation index; snapshot bodies still load and validate independently inside the hydration service.
- `CustodyStartupRecoveryPlanner` distrusts repository order, validates/deduplicates the bounded index, and invokes the existing snapshot hydrate/reconcile path once per selected operation.
- A validated memory lease store issues monotonic epochs and rejects overlapping runs when planners share the same server-owned store. Cancellation requires the exact active run ID and epoch.
- A persisted-in-contract, memory-only operation-ID cursor prevents later operation IDs from starving when a configured run budget is smaller than the index and resumes safely when the indexed set changes.
- Transient infrastructure failures receive one attempt per explicit run and quarantine after the configured third failure. Permanent validation, authorization, state, and conflict failures quarantine immediately.
- One bad or throwing operation cannot stop later independent operations in the same run. Quarantined operations are reported but not executed again.
- Every run produces a closed, frozen, bounded schema-v2 report. Report IDs, lease epoch, cancellation state, budget, cursor evidence, counts, order, attempts, failures, timestamps, and schema-v1 quarantine records validate independently; a completion-clock outage degrades the timestamp without discarding completed recovery evidence.
- This planner is not automatically wired to server startup and does not dispatch analytics, persist reports, clear quarantine, or coordinate multiple servers.

See `docs/technical/CUSTODY_STARTUP_RECOVERY_PLANNER.md` for retry classification and `docs/technical/CUSTODY_RECOVERY_LEASE.md` for lease, cancellation, and resume contracts.

## Vehicle states

Candidate -> Reserved -> Acquired -> InTransit -> Stored

Stored <-> InBay

Stored -> Listed -> Sold

Stored -> Dismantling -> PartedOut

Stored -> Scrapping -> Scrapped

Stored <-> Displayed

Invalid transitions are rejected. Irreversible operations lock the record with an operation ID and reason.

## Client/server boundary

The client may request an action and render responsive effects. The server validates identity, ownership, state, proximity/context, price, prerequisites, quantity, time envelope, rate, and exactly-once operation status. Hidden traits and privileged definitions remain server-only until an approved reveal view is produced.

## Canonical contract modules

- `PlayerProfileTypes` plus server-only `PlayerProfileFactory` and `PlayerProfileValidator`
- `VehicleRecordTypes` and `VehicleRecordValidator`
- `PartRecordTypes` and `PartRecordValidator`
- `ProvenanceTypes`, `ProvenanceEventValidator`, and `ProvenanceLedgerService`
- `CustodyWriteSetTypes`, `CustodyJournalTypes`, their validators, and `CustodyRecoveryService`
- `CustodyRecoveryTypes`, `CustodyRecoveryOutcomeValidator`, and transaction hydration/reconciliation
- `CustodySnapshotTypes`, `CustodySnapshotValidator`, and `CustodySnapshotHydrationService`
- `CustodyRecoveryPlannerTypes`, `CustodyRecoveryPlannerValidator`, and `CustodyStartupRecoveryPlanner`
- `CustodyRecoveryLeaseTypes`, `CustodyRecoveryLeaseValidator`, and `MemoryCustodyRecoveryLeaseStore`
- `TransactionBoundary` and `TransactionValidator`
- `RemoteSecurityService`, `IntentSchemas`, and `RateLimits`
- `AnalyticsDispatcher`, `AnalyticsConfig`, and `AnalyticsEventValidator`
- `PersistenceContract` with a disabled memory-only test adapter
- `ErrorCodes`, `Result`, `StructuredLogger`, and stable ID validation
