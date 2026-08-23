# Part Removal Foundation

Status: **Validated server/domain infrastructure on an isolated draft branch. No endpoint, physical interaction, storage profile, sale, repair, or persistent settlement is enabled.**

## Explorer structure

```text
ReplicatedStorage
  Shared
    Config
      PartRemovalConfig
    Types
      PartRemovalTypes
      ProvenanceTypes
    Validation
      PartRemovalReceiptValidator
      PartRemovalWriteSetValidator
      ProvenanceEventValidator

ServerScriptService
  Server
    Services
      PartRemovalService
      ProvenanceLedgerService
      TransactionBoundary
    Tests
      PartRemovalFoundationTest
```

## Authoritative flow

```text
server-resolved removal intent
  -> closed request validation
  -> authoritative vehicle/part/definition validation
  -> in-process vehicle and part locks
  -> TransactionBoundary Pending record
  -> current-owner authorization
  -> allowed vehicle state + discovered part + exact slot link checks
  -> stage paired PartRemoved events and record projections
  -> validate closed two-record write set
  -> optional atomic batch sink
  -> commit both provenance chains
  -> TransactionBoundary Committed record
  -> return closed client-safe receipt
```

The request fingerprint includes operation, actor, vehicle, exact part, source slot, and the server-configured destination. An exact retry returns the original receipt without duplicating a history entry or cloning the part. Reusing the operation for a different part or slot is a conflict.

## Movement invariants

- Vehicle and part UUIDs must match the authoritative request and registered ledger entities.
- Vehicle owner and part-location owner must both equal the server-resolved actor.
- Vehicle state must be `Stored`, `InBay`, or `Dismantling`.
- The vehicle slot must reference the exact part, and the part must independently reference the same vehicle and slot.
- The part must already have authoritative discovery evidence.
- Another operation's in-memory or record lock blocks settlement; matching locks clear only in the committed projections.
- The vehicle clears exactly one slot and appends one bounded `{partId, slotDefinitionId, removedAt, operationId}` entry.
- The exact same part UUID moves from `Installed` to `Inventory`; it cannot remain installed and stored simultaneously.
- Owner, `originalFloat`, wear seeds, originality, matching-numbers truth, original vehicle/serial, definition identity, creation identity, and mechanical health do not change.

## Atomic lineage

The ledger stages a vehicle event referencing the exact part and a part event referencing the source vehicle. Both share operation, actor, owner-before/after, source slot, destination, and server timestamp. It validates both resulting records and complete history chains before invoking an optional batch sink or changing its indexes.

Event-ID collision, stale history/owner, invalid state, missing discovery, broken link, immutable-identity substitution, history capacity, or sink failure leaves both histories unchanged. A legacy single-event sink is rejected because it cannot prove all-or-nothing durability.

## Client boundary

`PartRemovalService` is server-only and creates no remote. A future endpoint may submit intent only and must bind actor identity from the authenticated `Player`; it must not accept a client price, destination, owner, float, condition, matching-number fact, location result, or record body.

The schema-v1 receipt exposes only operation, vehicle, exact item/definition, source slot, configured destination, resulting `Inventory` state, remaining installed count, and completion time. The authoritative write set remains server-only.

## Scope locks

- Memory-only ledger and transaction boundary; no DataStore or cross-server/session lock.
- `Inventory` is an abstract owned part-storage location. Profile capacity and a concrete garage/workbench repository are not connected yet.
- No ProximityPrompt, tool animation, physical detachment, client controller, UI, sound, VFX, or mobile control.
- No repair, restoration, sale, scrap, currency, valuation, analytics dispatch, commerce, trade, auction, or production publish.
- Transaction records and the two-record write set still require one durable atomic adapter before this can back an economy action.
