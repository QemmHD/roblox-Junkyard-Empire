# Master Phase 1 Foundation

## Exact Explorer structure

```text
ReplicatedStorage
  Shared
    Config
    Definitions
      ContentRegistry
      IroncladMule                  (compatibility view)
      Vehicles
        IroncladMule
      Parts
        EngineBlock
        Transmission
        Differential
        StarterMotor
        SteelWheel
        SteeringWheel
    Net
    Types
      VehicleDefinitionTypes
      PartDefinitionTypes
      VehicleRecordTypes
      PartRecordTypes
      PartTypes
      TransactionTypes
      ...existing approved types
    Util
      DeterministicRng
      Id
      Result
      ErrorCodes
    Validation
      VehicleDefinitionValidator
      PartDefinitionValidator
      ContentRegistryValidator
      VehicleRecordValidator
      PartRecordValidator
      TransactionValidator
      ...existing approved validators

ServerScriptService
  Server
    Bootstrap
    Adapters
      PersistenceContract
      MemoryPersistenceAdapter
      MemoryVehicleRepository      (legacy regression adapter)
    Domain
      PlayerProfileFactory
      WreckGenerator               (legacy regression generator, now uses foundation RNG/instances)
    Migrations
      VehicleRecordMigrations
      PartRecordMigrations
    Services
      IdService
      VehicleInstanceService
      PartInstanceService
      SchemaMigrationService
      TransactionBoundary
      ...existing approved contract services
    Tests
      FoundationContractTest
      PhaseZeroContractTest
      PhaseOneCoreLoopTest
      MasterFoundationTest
    PrototypeRuntime               (disabled by feature flag)
```

No client tree or remote object is required by this phase.

## Module responsibilities

- Definition modules contain immutable shared content only; no player state or random calls.
- `ContentRegistryValidator` verifies every definition and cross-reference before the server reports ready.
- `VehicleInstanceService` creates complete schema-v2 vehicle records from a validated definition and bounded server inputs.
- `PartInstanceService` creates unique schema-v2 part records and enforces collector-identity immutability across mutations.
- `DeterministicRng` provides explicit named streams so adding a future roll in one domain does not silently reroll another.
- `IdService` is the only authoritative ID factory. Deterministic IDs exist for audit/fixtures; normal creation can use GUIDs.
- `SchemaMigrationService` copies input, applies every numbered step, rejects gaps/future schemas, and validates final output.
- `PersistenceContract` keeps profiles, unique vehicles, unique parts, and transaction logs separate while requiring a profile session lock and heartbeat.
- `TransactionBoundary` provides replay-safe operation identity and recoverable transaction status.

## Server and client responsibility

The server owns definitions accepted into the registry, seeds, random streams, unique IDs, original float fields, matching-number facts, ownership, records, migrations, session locks, and transactions. There is no active client responsibility in this foundation build. Later clients may display approved projections and send bounded intents only.

## Persistence interface

Required adapter methods are `acquireSession`, `heartbeatSession`, `releaseSession`, profile `load`/`save`, `loadVehicle`/`saveVehicle`, `loadPart`/`savePart`, and `appendTransaction`/`getTransaction`. The checked-in memory adapter exists only to exercise ownership, isolation, precision, immutable fields, transaction progression, and interface completeness. `FeatureFlags.Persistence` is false and no DataStore service is referenced.

## Setup

1. Install pinned Rojo with `tools\Install-Rojo.ps1` if `.tools\rojo-7.7.0\rojo.exe` is absent.
2. Run `tools\Test-StudioSync.ps1`.
3. Mirror/connect `src/shared` to `ReplicatedStorage/Shared` and `src/server` to `ServerScriptService/Server`.
4. Confirm `BuildConfig.BuildVersion` is `0.3.0-master-foundation` and every gameplay/platform feature flag is false.
5. Press Studio Play and inspect Output.

## Studio verification

- Output must report all baseline, Phase 0, legacy core-loop, and master-foundation checks passed.
- `Workspace.CoreLoopPrototype` and `Workspace.AcquisitionTestYard` must not exist.
- ReplicatedStorage must contain zero RemoteEvents and zero RemoteFunctions created by this project.
- Stopping Play must leave no saved runtime objects.
- Filesystem and Studio script counts/hashes must match after normalized newline comparison.

This phase proves architecture only. It does not prove crane-terminal gameplay, part discovery fun, economy quality, persistence durability, or commercial readiness.
