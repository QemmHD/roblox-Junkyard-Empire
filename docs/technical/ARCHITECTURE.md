# Runtime Architecture

## Principles

Definitions, domain services, presentation, and platform adapters stay separate. Each service owns one domain and exposes a narrow API. Services exchange structured results rather than mutating one another's private tables.

## DataModel target

```text
ReplicatedStorage/Shared
  Config/
  Types/
  Definitions/
  Net/
  Validation/
  Util/

ServerScriptService/Server
  Bootstrap
  Services/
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

## Phase 1 bounded prototype implementation

- `WreckGenerator` deterministically creates one valid Ironclad Mule candidate and keeps its fault/positive trait server-only.
- `CoreLoopService` owns the per-session candidate lifecycle, reveal authorization, acquisition decision, canonical state transitions, exactly-once cash charge, and profile reference.
- `MemoryVehicleRepository` retains validated vehicle records for the running development server only.
- `MemoryPersistenceAdapter` retains the corresponding profile ownership under the existing session lock; `FeatureFlags.Persistence` remains false because no DataStore is used.
- `PrototypeRuntime` creates one primitive wreck and a sequential ProximityPrompt at server runtime. It does not alter the saved Workspace or accept client-authored prices, state, ownership, or hidden facts.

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
