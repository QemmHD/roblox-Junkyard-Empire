# Custody State Hydration and Transaction Reconciliation

Status: **Validated memory-only infrastructure on an isolated draft branch. No DataStore, endpoint, currency settlement, or live behavior is enabled.**

## Explorer structure

```text
ReplicatedStorage
  Shared
    Types
      CustodyRecoveryTypes
      TransactionTypes
    Validation
      CustodyRecoveryOutcomeValidator
      TransactionValidator

ServerScriptService
  Server
    Adapters
      MemoryPersistenceAdapter
    Services
      CustodyRecoveryService
      CustodyTransferService
      ProvenanceLedgerService
      TransactionBoundary
    Tests
      CustodyStateHydrationTest
```

## Restart-safe coordination model

The previous slice proved that a complete custody write set can be staged, applied, and recovered. This slice connects that evidence to the transaction record that initiated the transfer.

```text
load validated baseline vehicle/part lineage
  -> register baseline in a fresh provenance ledger
  -> hydrate persisted Pending/Failed transaction record and matching outcome
  -> preview and validate the authoritative custody journal entry
  -> reconstruct the exact original transaction fingerprint from the write set
  -> reject missing, terminal-invalid, or mismatched transaction state before ledger mutation
  -> recover or confirm the complete custody bundle
  -> reconcile the same transaction record to Committed
  -> exact player/server retry returns the recovered write set without rerunning settlement
```

`CustodyRecoveryService.preview` is read-only. `CustodyTransferService` uses it to derive the vehicle, owners, actor, operation, and exact installed-part set before recovery. `TransactionBoundary.validateReconciliationRequest` must match that reconstructed request fingerprint before the journal can apply.

## Transaction hydration

`TransactionBoundary.hydrate(record, outcome)` accepts one validated stored record:

- Pending requires no outcome.
- Committed requires a successful outcome.
- Rejected or Failed requires a failure outcome with the exact stored result code.
- Exact hydration replays.
- A changed record or outcome under the same operation conflicts.

Hydration does not invoke the record sink because it represents data already loaded from that sink. A later exact `execute` call returns the hydrated terminal outcome without invoking the handler.

Transaction requests and records now reject unknown top-level fields. Result payloads remain server-internal; request payloads still pass the existing bounded safe-data validator.

## Reconciliation rules

`TransactionBoundary.reconcileCommitted` requires an explicit server evidence policy and accepts only:

- a Pending record whose final status was never durably acknowledged;
- a Failed record with `PERSISTENCE_UNAVAILABLE`; or
- a Failed record with `RECOVERY_REQUIRED`, used when settlement completed but the completion clock/audit step failed.

Rejected records and unrelated internal failures cannot be rewritten. The request fingerprint must match exactly. A previously Committed record can only replay the identical successful outcome.

Record-sink writes are reversible in memory: a thrown error, `false`, or failed Result restores the prior record. Completion clocks are protected; a start-clock failure creates no record, while a completion-clock failure creates an auditable `RECOVERY_REQUIRED` record.

## Memory persistence transition guard

The development `MemoryPersistenceAdapter` now permits only:

- exact record replay;
- Pending to one terminal state; or
- a recoverable Failed record to Committed.

Operation identity, definitions, actor, request fingerprint, start time, and related entity IDs cannot change. Reconciliation cannot introduce or alter currency/balance projections, and completion time cannot move backward. A Rejected or Committed record cannot be rewritten into another terminal result.

## Binding and security invariants

- A recovery service must use the exact custody journal configured on its provenance ledger.
- A transfer service must use a recovery service bound to the exact same provenance ledger.
- A transaction fingerprint mismatch fails before journal/ledger mutation.
- Journal recovery evidence must pass the schema-v1 closed `CustodyRecoveryOutcome` validator.
- The recovered write set remains the transaction's immutable successful outcome.
- Exact transfer or reconciliation retry cannot duplicate lineage or owner counts.
- Permanent part float, wear identity, matching-number identity, origin, and installation links remain unchanged.
- No client can hydrate a transaction, preview a journal, provide recovery evidence, or reconcile status; all APIs are server-only and no remote exists.

## Scope locks and production gap

`CustodyStateHydrationInfrastructure` enables validation only. `Persistence`, `RemoteEndpoints`, economy mutation, analytics dispatch, monetization, and multiplayer economy remain false.

The tests simulate a fresh process by carrying memory snapshots into new service instances. They do not load from DataStore, enumerate a player's complete record set, migrate live records, coordinate profile sessions across servers, persist transaction outcomes durably, move records between owner partitions, or schedule automatic recovery. Those capabilities remain mandatory before any valuable player-facing custody mutation is enabled.

The descendant `0.4.6-custody-snapshot-repository` slice replaces the tests' loose set of carried values with one closed, bounded, independently validated hydration input and an append-only memory repository. It remains non-durable and does not enable a startup scheduler or DataStore; see `docs/technical/CUSTODY_SNAPSHOT_REPOSITORY.md`.
