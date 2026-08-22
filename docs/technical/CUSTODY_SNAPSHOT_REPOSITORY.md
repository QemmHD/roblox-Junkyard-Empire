# Custody Snapshot Repository and Bounded Restart Hydration

Status: **Validated memory-only infrastructure on an isolated draft branch. No DataStore, endpoint, currency settlement, or live behavior is enabled.**

## Explorer structure

```text
ReplicatedStorage
  Shared
    Config
      CustodySnapshotConfig
    Types
      CustodySnapshotTypes
    Util
      CanonicalValue
      TransactionFingerprint
    Validation
      CustodySnapshotValidator

ServerScriptService
  Server
    Adapters
      MemoryCustodyJournalAdapter
      MemoryCustodySnapshotRepository
    Services
      CustodySnapshotHydrationService
      CustodyTransferService
      ProvenanceLedgerService
      TransactionBoundary
    Tests
      CustodySnapshotRepositoryTest
```

## Snapshot contract

One schema-v1 `CustodySnapshot` contains:

- the custody transfer operation ID;
- the complete pre-transfer `RecoveryResult`, including vehicle, installed parts, and genesis provenance events;
- the exact Pending or Committed journal entry and its complete custody write set;
- the exact Pending, recoverable Failed, or Committed transaction record; and
- the server capture time.

The memory contract is capped at 64 snapshots and 64 installed parts per snapshot. These are development safety bounds, not production storage sizing.

## Cross-record validation

Validation is not a collection of independent shape checks. It also proves:

1. the baseline owner is the write set's prior owner and transaction actor;
2. vehicle identity and every installed slot/part identity are complete and unchanged;
3. each destination record is exactly the baseline record projected through its matching ownership event;
4. `originalFloat`, wear seeds, originality, matching-number identity, mechanical health, restoration state, and all unrelated fields are unchanged;
5. history gains exactly the authenticated event, ownership changes exactly once, the owner count increments exactly once, and only the matching operation lock may clear;
6. the transaction operation, definitions, actor, related vehicle, zero-economy projection, and canonical request fingerprint match the exact journal write set; and
7. all persisted and capture timestamps are monotonic.

Unknown snapshot fields, future schema versions, missing/extra parts, changed projections, unrelated failures, Rejected transactions, a Committed transaction with a Pending journal, or `RECOVERY_REQUIRED` without committed journal evidence fail closed.

## Hydration sequence

```text
load and independently validate immutable snapshot
  -> preflight journal hydration (read-only)
  -> preflight complete baseline ledger registration (read-only)
  -> preflight transaction/outcome hydration (read-only)
  -> hydrate exact persisted journal entry
  -> register complete baseline lineage
  -> hydrate exact transaction record and derived status-compatible outcome
  -> recover/authenticate complete custody write set
  -> reconcile transaction to Committed
```

All three targets are preflighted before the first in-memory hydration mutation. These operations do not yield. A journal, immutable ledger registration, or transaction conflict therefore aborts without partially hydrating another target. Exact same-service hydration and reconciliation retries replay without duplicating lineage or owner counts.

## Repository and binding rules

`MemoryCustodySnapshotRepository` validates before save, deep-copies internal state, deep-freezes every returned snapshot, enforces capacity, and allows only an exact replay under an existing operation ID. It has no update/delete API.

The hydration coordinator requires:

- a hydratable journal;
- a provenance ledger bound to that exact journal;
- a recovery-enabled transfer service bound to that exact ledger; and
- a repository exposing only validated snapshot loads.

Split or recovery-disabled wiring fails construction. No client entry point or RemoteEvent exists.

## Transaction status matrix

| Snapshot transaction | Journal | Hydration/recovery meaning |
|---|---|---|
| Pending | Pending | crash after write-ahead stage; recover bundle, acknowledge journal, reconcile transaction |
| Pending | Committed | settlement/journal completed but final transaction record was not acknowledged |
| Failed / `PERSISTENCE_UNAVAILABLE` | Pending or Committed | persistence acknowledgement failed; exact evidence may reconcile |
| Failed / `RECOVERY_REQUIRED` | Committed only | settlement completed but completion audit/clock failed |
| Committed | Committed only | rebuild final ledger state and replay exact committed outcome |
| Rejected or unrelated Failed | any | invalid snapshot; no recovery authority |

## Scope locks and production gap

`CustodySnapshotInfrastructure` enables only memory-domain validation. `Persistence`, `RemoteEndpoints`, acquisition, economy mutation, analytics dispatch, monetization, and multiplayer economy remain false.

The next persistence phase still needs a production record repository, profile/session ownership, consistent snapshot capture, DataStore retries, startup enumeration, retry/backoff scheduling, quarantine and observability, cross-owner partition settlement, backup/recovery policy, migration, and load testing. Nothing in this slice authorizes live valuable-item movement.

The descendant `0.4.7-custody-startup-recovery` slice adds bounded memory-only enumeration, fair orchestration, retry accounting, quarantine, and validated reports around this repository. It does not enable automatic startup execution or durable storage; see `docs/technical/CUSTODY_STARTUP_RECOVERY_PLANNER.md`.
