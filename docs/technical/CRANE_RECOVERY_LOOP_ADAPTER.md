# Crane Recovery Loop Adapter

Status: **Validated on an isolated draft branch. The live Roblox experience was not modified or published.**

## Purpose

This slice binds the owner-playtest-gated Phase 3 crane presentation to the existing server-owned recovery, collectible identity, progressive discovery, provenance, and exact-part movement loop. It deliberately reuses the authoritative contracts from the crane vertical slice and recovery/part-loop integration instead of creating parallel vehicle or part schemas.

The connected runtime path is:

```text
server validates recovery intent
  -> Phase 2 commits one deterministic RecoveryResult
  -> connected loop registers that exact vehicle and every exact part
  -> reveal client receives only bounded presentation facts
  -> crane reaches its authoritative delivery checkpoint
  -> same active VehicleRecord transitions InTransit to Stored
  -> inspection begins with generated facts hidden
  -> server actions progressively reveal vehicle, component, origin, matching, and float facts
  -> exact discovered PartRecord can move from its exact slot to owned part storage
```

## Runtime composition

`PhaseThreeRuntime.server.lua` now constructs one shared in-memory composition:

- `ProvenanceLedgerService`
- `InspectionService`
- `RecoveryDiscoveryIntegrationService`
- `PartRemovalService`
- `RecoveryPartLoopService`
- `RecoveryExperienceService`

`RecoveryExperienceService` receives the connected loop as an injected server dependency. When that dependency is present, it owns the recovery-preparation gate and the delivery checkpoint. Supplying both the connected loop and a second recovery-preparation callback is rejected at construction.

## Pre-settlement registration

Before the recovery purchase transaction commits, `RecoveryService` passes the fully generated server result to `registerCommittedRecovery`. A rejected or malformed registration aborts the transaction before the development-memory balance changes or presentation intake is created.

Successful registration retains the exact generated:

- recovery and vehicle IDs;
- vehicle definition, source pool, owner, state, condition, and mileage;
- installed part IDs and exact slot relationships;
- part definition, float bounds, permanent `OriginalFloat`, wear seeds, mechanical health, originality, matching-number identity, and original-vehicle lineage; and
- genesis provenance.

The client cannot provide or replace any of these facts.

## Authoritative delivery

The service creates one server operation ID for delivery and stores it inside the server-only intake. The ID is never accepted from the client. Both the normal crane completion callback and the presentation-recovery failsafe call `completeDelivery` with server-derived owner, recovery, and vehicle identity.

Presentation cannot advance to `AwaitingDisposition` unless the active vehicle reaches `Stored`. A failed delivery dependency leaves presentation in `Delivering` and the active wreck in `InTransit`; a retry reuses the same operation ID. The connected loop's exact replay semantics prevent a duplicate delivery or award.

## Progressive client projection

The reveal and disposition views no longer expose facts that inspection has not discovered. In connected mode, the presentation projection omits:

- condition band and mechanical health;
- mileage and history;
- appraisal minimum and maximum; and
- quick-sell value.

The temporary interface renders explicit unknown/inspection-required states. Quick Sell is disabled because the current presentation remote does not yet expose the approved progressive inspection projection or a server-authoritative inspected-sale contract.

The existing loop remains the fact authority:

```text
inspection_walkaround
  -> vehicle identity and basic condition

inspection_component_survey
  -> installed component identity and mechanical condition

inspection_serial_verification
  -> originality and matching-number facts

inspection_collector_measurement
  -> exact permanent float and collector metrics
```

Unrevealed keys are absent rather than populated with secret values.

## Disposition replay guard

After Store or legacy disconnected Quick Sell completes, the session records the completed recovery operation before clearing intake. Reusing that recovery operation cannot reopen the terminal intake, consume a new seed, reroll a wreck, or create another award. The original disposition transaction remains independently replay-safe through its transaction ID.

## Remote and scope boundary

This branch retains only the two reviewed Phase 3 runtime remotes:

- `JunkyardEmpireRemotes.RecoveryIntent` (`RemoteFunction`)
- `JunkyardEmpireRemotes.RecoveryState` (`RemoteEvent`)

The intent endpoint still validates closed schemas, player proximity, phase state, rate limits, and server-owned settlement. No inspection/removal remote has been added. `Inspection`, `Persistence`, `EconomyMutations`, `AnalyticsDispatch`, `Monetization`, and `MultiplayerEconomy` remain disabled.

No DataStore, commerce, production analytics, restoration, auction, towing, trading, multiplayer economy, final map, or live publish is part of this slice.

## Next bounded integration

Expose the existing server-owned progressive inspection projection through the reviewed intent/security boundary, without returning unrevealed facts or allowing client-authored condition, float, matching, value, ownership, or results. After that projection is playable, connect the exact-part removal intent and keep the same-item, one-location invariants. Both steps remain Studio and physical-phone gated before merge.
