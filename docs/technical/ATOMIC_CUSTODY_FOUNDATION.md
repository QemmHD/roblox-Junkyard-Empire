# Atomic Custody Foundation

Status: **Validated server/domain infrastructure on an isolated draft branch. No sale, trade, endpoint, or persistent settlement is enabled.**

## Explorer structure

```text
ReplicatedStorage
  Shared
    Config
      CustodyConfig
    Types
      CustodyWriteSetTypes
    Validation
      CustodyWriteSetValidator

ServerScriptService
  Server
    Services
      CustodyTransferService
      ProvenanceLedgerService
      TransactionBoundary
    Tests
      AtomicCustodyFoundationTest
```

## Transaction flow

```text
server-resolved transfer intent
  -> closed request validation
  -> TransactionBoundary Pending record
  -> current-owner authorization
  -> exact installed-part bundle validation
  -> stage one ownership event and record projection per entity
  -> validate every staged chain and record
  -> optional atomic batch sink
  -> commit vehicle and every installed part together
  -> TransactionBoundary Committed record
```

The transaction fingerprint includes vehicle ID, expected/current owner, destination owner, and a server-resolved set of every installed part ID. An exact retry returns the original frozen result. Reusing the operation with a different owner or part set is a conflict.

## Bundle invariants

- The supplied vehicle must validate and match the request vehicle ID.
- The supplied part set must be an exact one-to-one match for `vehicleRecord.installedPartIds`.
- Every part must be unique, Installed in the named vehicle and slot, and owned by the same user as the vehicle.
- The vehicle and all parts must be registered at the same provenance owner/history heads.
- Registered immutable identity is fingerprinted. A substituted `originalFloat`, wear seed, matching-number fact, original vehicle/serial, definition identity, or creation identity is a conflict.
- Only configured vehicle states (`InTransit`, `Stored`, `Displayed`, and `Listed`) are transferable.
- Another operation's vehicle or part lock blocks settlement. A matching operation lock is released in the projected committed record.
- Vehicle and part `previousOwnerCount` each increment exactly once.
- Installed parts remain installed; their collector identity and vehicle relationship do not change.

## Atomic append

`ProvenanceLedgerService` stages all vehicle/part events before mutating its indexes. Event IDs are reserved across the batch so an intra-bundle collision fails before commit. Capacity, stale owner/history, invalid state, malformed record, immutable-identity substitution, or missing part also fails before commit.

A schema-v1 `CustodyWriteSet` contains the operation/actor/custody transition, vehicle ID, complete projected vehicle/part records, all ownership events, and the maximum prepared timestamp. `CustodyWriteSetValidator` independently proves its closed shape, exact bundle membership, event-to-record history links, owner consistency, timestamps, cleared locks, and transfer state.

A batch persistence hook receives one recursively frozen validated write set while the in-memory ledger is still unchanged. The ledger commits only if that hook succeeds. A legacy per-event sink cannot be used for bundle settlement because it could acknowledge only part of the transfer.

## Server/client boundary

`CustodyTransferService` is server-only and has no remote. Its public request accepts only operation ID, server-resolved actor, vehicle ID, expected owner, and destination owner. Records and installed-part membership come from the authoritative server caller, not the client. Event IDs, timestamps, previous owners, prices, values, floats, conditions, or arbitrary metadata are never accepted.

## Scope locks

`AtomicCustodyInfrastructure` enables validation only. There is no sale price, balance change, inventory transfer, real persistence, cross-server lock, RemoteEvent, RemoteFunction, trade, auction, scrap, repair, restoration, or production publish. A future economic workflow must settle currency and this custody bundle through a durable atomic adapter before becoming player-facing.

The descendant `0.4.4-custody-journal-recovery` slice now proves a bounded memory write-ahead and recovery interface for this write set. It does not change the real-persistence requirement; see `docs/technical/CUSTODY_JOURNAL_RECOVERY.md`.
