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
- `RecoveryRollService` creates a planning blueprint. `RecoveryGenerationService` materializes a schema-valid InTransit VehicleRecord plus installed PartRecords and commits them into a deeply frozen schema-v1 RecoveryResult.
- `SalvageGuaranteeService` owns explicit pool counters and auditable directives. Rare-tier guarantees filter only family/trim eligibility; history, condition, and component rarity remain independent. High-value candidate-attempt hooks exist but are not enabled in starter balance.
- `RecoveryService` is a server-only development-memory transaction facade. It resolves seed, cost, access, balance, guarantee state, duplicate protection, and replay through the existing transaction boundary. It does not expose a remote or use real persistence.
- `RecoverySimulationService` runs the same validated probability blueprint path at scale, measures distributions/economy percentiles, and fails when data-driven ranges are violated.

See `docs/technical/WRECK_POOLS_AND_RECOVERY.md` for the exact contract and Explorer layout.

## Phase 3 crane recovery vertical slice

- `RecoveryExperienceService` composes the existing Phase 2 recovery authority with a development-memory player session, presentation state machine, disposition transactions, storage capacity, one property upgrade, and validated analytics. It never rerolls or edits a committed `RecoveryResult`.
- `PhaseThreeRuntime.server.lua` creates one `RecoveryIntent` RemoteFunction and one server-to-client `RecoveryState` RemoteEvent only while Play is running. Exact intent schemas, per-player rate limits, proximity checks, active-lot state, operation IDs, and transaction replay protection keep the client untrusted.
- `RecoverySourceViewService` derives player-facing cost, rarity odds, damage/part risks, and guarantee progress directly from the validated server pool definitions. The UI owns no parallel odds table.
- `PhaseThreeWorldBuilder` creates the bounded test yard under `Workspace.JunkyardEmpirePhase3Runtime`, marked `RuntimeOnly=true` and `ProductionMap=false`. The terminal, functional lot, gantry, garage, central salvage, five future-lot shells, intake, disposition point, and upgrade are procedural primitives that disappear on Stop.
- `VehicleProxyFactory` supplies five clearly temporary fictional body silhouettes for presentation. The underlying authoritative production definition remains Ironclad Mule, and the UI labels both the committed result and its prototype visual.
- `RecoveryUIController`, `RecoveryPresentationController`, and `AudioController` own responsive presentation only. They render server views, request intent, respect `GuiService.ReducedMotionEnabled`, provide gamepad selection and touch-safe targets, and cannot submit price, value, ownership, rarity, condition, seed, or outcome.
- Delivery uses an authored anchored trolley/cable/hook path with a controlled landing bounce, dust, and audio. If preparation or animation throws, the server places the same committed result safely at intake and resumes at disposition.

See `docs/technical/CRANE_RECOVERY_VERTICAL_SLICE.md` for the exact runtime, intent, recovery, and scope contracts.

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
- `TransactionBoundary` and `TransactionValidator`
- `RemoteSecurityService`, `IntentSchemas`, and `RateLimits`
- `AnalyticsDispatcher`, `AnalyticsConfig`, and `AnalyticsEventValidator`
- `PersistenceContract` with a disabled memory-only test adapter
- `ErrorCodes`, `Result`, `StructuredLogger`, and stable ID validation
