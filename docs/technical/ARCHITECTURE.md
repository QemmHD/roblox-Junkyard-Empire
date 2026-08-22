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
