# Recovery-to-Discovery Integration

Status: **Validated server/domain integration on an isolated draft branch. No endpoint, final UI, real persistence, or live publish is enabled.**

## Dependency and purpose

This slice is stacked on the collector-discovery and provenance-ledger dependency chain represented by draft PR #8. It does not merge the owner-playtest-gated crane branch in PR #5. Instead, it provides the narrow server seam that PR #5's committed `RecoveryResult` can call after its authoritative wreck roll is prepared.

The connected domain flow is:

```text
validated recovery intent
  -> server generates one immutable RecoveryResult
  -> integration validates the complete vehicle/part/provenance graph
  -> inspection registry receives the exact generated records
  -> provenance ledger atomically registers every genesis event
  -> recovery transaction settles once
  -> owner begins with an empty inspection projection
  -> semantic inspection actions progressively reveal approved facts
```

## Explorer structure

```text
ReplicatedStorage
  Shared
    Types
      RecoveryDiscoveryTypes
    Validation
      RecoveryDiscoveryReceiptValidator

ServerScriptService
  Server
    Services
      RecoveryDiscoveryIntegrationService
      RecoveryService
    Tests
      RecoveryDiscoveryIntegrationTest
```

## Authoritative registration contract

`RecoveryDiscoveryIntegrationService.registerCommittedRecovery` accepts a complete server-generated `RecoveryResult`; it does not accept a client request shape. `RecoveryResultValidator` must first prove the exact vehicle, installed parts, permanent collector facts, owner, source, and genesis lineage.

Registration acquires deterministic operation, vehicle, and part locks. It then registers the same recovery snapshot with `InspectionService` and `ProvenanceLedgerService`. A failed provenance registration removes a newly created inspection registration. Exceptions fail closed, locks always release, and an exact retry returns the original immutable receipt. Reusing a recovery ID with different facts, or attempting to register the same vehicle/part identity under a different recovery, is a conflict.

`RecoveryService` now supports an optional server-only `onRecoveryPrepared` gate. The development-memory recovery transaction invokes this gate after generation, duplicate checks, and a final balance check, but before its one-time charge and result commit. A rejected or malformed hook result aborts settlement. The current adapters are synchronous in-memory infrastructure; future durable settlement must place recovery, collectible records, ledger registration, and currency mutation inside the approved persistent transaction/recovery boundary.

## Server-only registration receipt

The schema-v1 `RegistrationReceipt` records only integration evidence:

- recovery/transaction identity;
- exact vehicle instance and definition;
- server-resolved owner and source pool;
- generation timestamp and structural condition;
- exact slot-to-part instance relationships; and
- part and genesis-event counts.

The receipt is recursively frozen and strictly validated. It is a server-domain receipt, **not** a client view model. In particular, its installed part IDs must not be replicated before the inspection graph reveals component inventory.

## Progressive discovery boundary

The integration delegates player-facing reads to the existing `InspectionService` and `DiscoveryProjectionService`. The owner initially receives no generated facts. The current configured progression can reveal:

1. vehicle identity and a basic condition band;
2. installed component identity plus mechanical health;
3. originality and matching-numbers results;
4. exact permanent `OriginalFloat`, definition bounds, and collector metrics; and
5. other configured mileage, source-history, and estimated-range facts through their own actions.

Unrevealed facts are absent rather than populated with hidden placeholders. Generation seed, guarantee state, internal preliminary value, quick-sell value, recovery cost, and unearned collector identity never enter the inspection projection.

## Collector invariants

- Vehicle and part UUIDs are the exact objects produced by recovery generation; nothing is cloned or rerolled.
- Each installed part retains its exact vehicle and slot relationship.
- `OriginalFloat` stays within the PartDefinition's `minFloat`/`maxFloat` and is immutable after creation.
- Mechanical health may change through a future repair projection without changing float.
- Originality, matching-numbers identity, original vehicle/serial, wear seeds, and creation time remain immutable.
- Genesis provenance links every part back to the awarded vehicle, source pool, source region, owner, recovery operation, and timestamp.
- Only the authoritative owner may begin or advance inspection.

## Scope locks

`RecoveryDiscoveryIntegrationInfrastructure` enables validation and server-memory composition only. `RemoteEndpoints`, `Inspection`, `Acquisition`, `Persistence`, `EconomyMutations`, `Monetization`, and production analytics dispatch remain false. This slice creates no RemoteEvent, RemoteFunction, DataStore call, commerce path, Workspace object, map, crane rig, final interface, repair, sale, auction, towing, or multiplayer behavior.

The next gameplay-facing integration should wire PR #5's already committed recovery result into this server seam without allowing its reveal animation to influence the result. Owner Studio and physical-phone review remain required before any such combined branch is merged. After that dependency is proven, the next domain slice should move the same unique `PartRecord` from `Installed` to owned part storage through an atomic part-removal transaction.
