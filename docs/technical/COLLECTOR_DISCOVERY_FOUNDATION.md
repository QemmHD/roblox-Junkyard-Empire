# Collector Discovery Foundation

Status: **Validated server/domain infrastructure on an isolated draft branch. No player-facing runtime is enabled.**

## Explorer structure

```text
ReplicatedStorage
  Shared
    Config
      CollectorFloatConfig
      InspectionConfig
    Types
      CollectorFloatTypes
      InspectionTypes
    Validation
      InspectionConfigValidator
      InspectionProgressValidator

ServerScriptService
  Server
    Services
      CollectorFloatService
      DiscoveryProjectionService
      InspectionService
    Tests
      CollectorDiscoveryFoundationTest
```

## Responsibility split

- `InspectionConfig` is a versioned progression graph. It defines nine discoverable fact groups, seven semantic inspection actions, prerequisites, and filtered notable-part tags. Tuning or reordering this graph does not require rewriting the services.
- `InspectionConfigValidator` rejects duplicate or unreachable facts, duplicate or unknown action references, invalid localization/definition IDs, invalid tag filters, rootless graphs, and cycles.
- `InspectionProgressValidator` validates owner/vehicle/audit identity, timestamps, revision count, completed prerequisites, and the exact relationship between completed actions and earned facts.
- `CollectorFloatService` computes exact definition-relative collector metrics from the authoritative immutable PartRecord and PartDefinition.
- `InspectionService` registers a committed RecoveryResult, authorizes its owner, manages memory-only progress, makes repeated actions idempotent, and cleans up player/recovery state.
- `DiscoveryProjectionService` is the only component that creates a future client-facing view. It omits every fact that has not been earned and never includes generation seeds, guarantee state, exact internal valuation, quick-sell value, recovery cost, or undiscovered collector identity.

## Progressive disclosure graph

| Action | Prerequisite | Newly visible facts |
|---|---|---|
| Walkaround | None | Vehicle identity, basic condition band |
| Odometer check | Walkaround | Exact mileage |
| Source research | Walkaround | Source/history and approved vehicle provenance tags |
| Market reference | Walkaround | Estimated value range only |
| Component survey | Walkaround | All physical slots, present/missing parts, mechanical health |
| Serial verification | Component survey | Originality, original-to-vehicle relationship, matching-numbers result |
| Collector measurement | Serial verification | Permanent OriginalFloat, definition-relative metrics, filtered notable traits |

The player may choose the mileage, source, market, and component branches in any order after the walkaround. Serial and collector identity remain deliberately gated behind physical component discovery.

## Float metrics

For a PartDefinition with bounds `[MinFloat, MaxFloat]`:

```text
AllowedRange = MaxFloat - MinFloat
DistanceFromMinimum = OriginalFloat - MinFloat
NormalizedFloat = DistanceFromMinimum / AllowedRange
FloatPercentile = NormalizedFloat * 100
```

A zero-width definition range safely resolves to normalized float and percentile `0`. Exact `OriginalFloat` precision is preserved; no display rounding is written back to the record. The returned absolute condition band remains separate from the definition-relative percentile.

`EstimatedRarityBandId` is only a configurable range-position heuristic. It is not a world rank, discovered-population percentile, market premium, or theoretical drop probability. Those claims require the later population index and economy phases.

## Security and lifecycle

- The server registers the complete validated RecoveryResult; a client cannot register or supply facts.
- Future client intent needs only actor context, vehicle ID, and semantic action ID. Price, value, float, ownership, matching numbers, or discovery results are never accepted.
- The RecoveryResult owner must match every begin, action, and view request.
- Actions fail until inspection begins and all configured prerequisites are complete.
- Repeating an already completed action returns the same revision and immutable view with replay metadata.
- Every projection is recursively frozen before leaving the service.
- Player cleanup removes memory progress; exact audit identity is required to unregister a recovery.

No RemoteEvent or RemoteFunction is created by this slice. `Inspection`, `RemoteEndpoints`, persistence, economy mutation, commerce, and multiplayer economy remain disabled.

## Known limits

- Inspection progress is server-lifetime memory only and is not connected to production persistence.
- There is no UI, prompt, tool animation, duration, skill check, rate limiter, or device input in this branch.
- The service consumes a committed RecoveryResult in tests but is not wired into the blocked player-facing crane runtime.
- Provenance event storage, world-record population indexes, collector valuation, and restoration effects remain future work.
