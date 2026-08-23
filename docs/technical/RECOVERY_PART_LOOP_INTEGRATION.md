# Recovery, Discovery, and Part-Removal Loop Integration

Status: **Validated server/domain integration on an isolated draft branch. No endpoint, final UI, real persistence, commerce, or live publish is enabled.**

## Purpose and dependency shape

This slice combines the reviewed recovery-to-discovery work from draft PR #16 with the exact-part removal foundation from draft PR #17. It adds the smallest server-owned active-wreck aggregate needed to carry one committed recovery through delivery, inspection, collectible discovery, and removal without rebuilding either parent contract.

The connected domain flow is:

```text
committed RecoveryResult
  -> exact vehicle and part records registered once
  -> active vehicle begins InTransit
  -> server completes delivery to Stored
  -> owner begins inspection with no generated facts revealed
  -> walkaround records vehicle discovery
  -> component survey atomically records discovery for every installed part
  -> later actions reveal origin, matching numbers, and permanent float
  -> server removes the exact discovered PartRecord from its exact slot
  -> same part enters owned abstract storage with identity and history preserved
  -> vehicle inspection projection shows the emptied slot without stale identity
```

PR #5, PR #7, and PR #14 remain separate owner-playtest-gated presentation branches. This slice does not merge their crane physics or UI.

## Explorer structure

```text
ReplicatedStorage
  Shared
    Config
      RecoveryPartLoopConfig
    Types
      DiscoveryWriteSetTypes
      RecoveryPartLoopTypes
    Validation
      DeliveryReceiptValidator
      DiscoveryWriteSetValidator

ServerScriptService
  Server
    Services
      InspectionService
      ProvenanceLedgerService
      RecoveryPartLoopService
    Tests
      RecoveryPartLoopIntegrationTest
```

## Active authoritative aggregate

`RecoveryPartLoopService.registerCommittedRecovery` accepts only a complete server-generated `RecoveryResult`. Existing validators prove vehicle identity, installed-part identity, permanent collectible facts, ownership, source, and genesis lineage before registration. Deterministically ordered operation, vehicle, and part locks prevent conflicting registration.

The service retains an in-memory active aggregate containing the exact `VehicleRecord` and `PartRecord` objects from the committed recovery. It does not clone a collectible into a second authoritative identity or reroll any field. Cross-recovery vehicle and part collisions fail closed, while an exact recovery retry returns the original immutable registration receipt.

## Delivery boundary

`completeDelivery` accepts a strict four-field server intent and permits only the configured `InTransit` to `Stored` transition. Owner, recovery, vehicle, operation, state, and finite integer time are validated. The result is a seven-field recursively frozen client-safe receipt containing no condition, price, float, matching-number, or valuation authority.

This is the authoritative memory state transition that a reviewed crane orchestrator can call after physical delivery. It does not itself create a rig, remote, animation, Workspace object, or durable delivery journal.

## Progressive discovery and provenance

`InspectionService` exposes a one-time server hook immediately before inspection progress commits. The connected loop uses it only for the two actions that create discovery history:

- `inspection_walkaround` appends the vehicle's discovered event;
- `inspection_component_survey` appends one discovered event for every currently installed part as a closed atomic batch.

The component batch must contain the complete installed set with exact owner, vehicle, slot, and item relationships. Every part event shares one operation and timestamp. Duplicate identities, missing parts, event-ID collision, partial replay, sink rejection, malformed relationships, or client-like injected fields commit neither part history nor inspection progress.

The existing inspection graph still controls what the client may know. Unrevealed facts are absent. Component identity and mechanical health appear only after the survey; originality and matching numbers require serial verification; exact `OriginalFloat` and collector metrics require collector measurement.

## Exact part movement

Removal delegates to the existing `PartRemovalService` and provenance ledger. The active aggregate applies the committed write set only after the transaction succeeds. One exact `ItemInstanceId` moves from `Installed` to owned abstract part storage, while the vehicle clears the exact slot and appends removal history.

The operation preserves:

- `OriginalFloat`, definition bounds, wear seeds, and wear-pattern seed;
- originality, matching-numbers identity, original vehicle, and serial;
- owner and item identity;
- discovery facts and genesis lineage; and
- paired vehicle/part removal provenance.

After removal, client projections are reconciled against the current aggregate. An emptied slot is shown as absent and cannot leak the removed part's stale identity or collector facts.

## Scope locks

`RecoveryPartLoopInfrastructure` enables this memory-only server composition. `RemoteEndpoints`, `Acquisition`, `Inspection`, `Persistence`, `EconomyMutations`, `Monetization`, and production analytics dispatch remain false. No DataStore, commerce call, RemoteEvent, RemoteFunction, map, crane rig, final interface, repair, restoration, selling, auction, towing, or multiplayer behavior is added.

The next safe step is to bind the owner-approved crane orchestrator to `registerCommittedRecovery` and `completeDelivery` behind a controlled server adapter, then present the existing progressive view model without allowing the reveal client to author facts. That combined visual/physics path remains owner Studio and physical-phone gated.
