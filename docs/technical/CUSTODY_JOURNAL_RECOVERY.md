# Custody Journal and Recovery Foundation

Status: **Validated memory-only infrastructure on an isolated draft branch. No DataStore, sale, endpoint, or live settlement is enabled.**

## Explorer structure

```text
ReplicatedStorage
  Shared
    Config
      CustodyJournalConfig
    Types
      CustodyJournalTypes
      CustodyWriteSetTypes
    Validation
      CustodyJournalValidator
      CustodyWriteSetValidator

ServerScriptService
  Server
    Adapters
      MemoryCustodyJournalAdapter
    Services
      CustodyRecoveryService
      CustodyTransferService
      ProvenanceLedgerService
    Tests
      CustodyJournalRecoveryTest
```

## Write-ahead flow

```text
validate complete custody bundle
  -> create and validate one CustodyWriteSet
  -> stage exact write set as Pending
  -> commit every vehicle/part event to the memory ledger
  -> acknowledge the same authenticated write set as Committed
  -> return transaction success
```

Journal staging and acknowledgement are owned by `ProvenanceLedgerService`, so a caller cannot accidentally wire the ledger to one journal and acknowledge another. The adapter requires the complete expected write set when acknowledging a commit. Operation ID alone is insufficient.

An exact stage or acknowledgement retry returns the existing result. Reusing an operation ID with a different valid write set is a conflict. Journal reads and recovery results are recursively frozen copies.

## Journal contract

A schema-v1 `CustodyJournalEntry` contains:

- operation ID;
- `Pending` or `Committed` status;
- the complete schema-v1 custody write set;
- monotonic staged timestamp;
- committed timestamp only after acknowledgement.

`CustodyJournalValidator` rejects unknown fields, malformed operations, invalid embedded write sets, operation mismatches, time reversal, pending entries with commit timestamps, and committed entries without valid commit timestamps.

The development adapter is bounded to 256 total entries and 64 pending entries. Smaller test capacities derive a safe pending limit automatically. It intentionally has no eviction or production durability because it exists only to prove the interface and recovery behavior.

## Recovery flow

`CustodyRecoveryService` loads and validates the journal entry, asks the ledger to authenticate the exact stored write set, preflights every entity, then does one of three things:

1. If no custody events are present, it applies the complete vehicle/part bundle.
2. If every custody event is already present and exact, it treats the ledger step as a replay.
3. If only part of the bundle is present or any owner/history/event/immutable identity differs, it returns a conflict and changes nothing.

After a successful apply or full replay, recovery acknowledges the journal entry as `Committed`. `recoverPending` attempts all pending operations and returns an immutable per-operation summary; one conflicted entry cannot starve an independent valid recovery.

## Recovery matrix

| Journal state | Ledger state | Result |
| --- | --- | --- |
| Pending | No bundle events applied | Apply all events, then acknowledge |
| Pending | All exact bundle events applied | Do not duplicate; acknowledge |
| Committed | Fresh ledger with baseline lineage | Hydrate all exact bundle events |
| Committed | All exact bundle events applied | Full replay |
| Pending or Committed | Partial/divergent lineage | Conflict; preserve journal for intervention |

All entity preconditions are checked before the first recovered event is committed. Event IDs remain globally unique, event-to-record history links remain exact, and duplicate event IDs inside a write set are rejected.

## Security and domain invariants

- A journal entry is not authority by operation ID alone; its complete write set must validate and match byte-for-byte canonical content.
- Recovery cannot run against a ledger without the trusted journal that authenticated the write set.
- Vehicle and installed-part ownership advance together or not at all.
- Exact replay cannot add another event or increment `previousOwnerCount` again.
- `originalFloat`, wear identity, matching-number identity, definition/origin identity, and installation links remain unchanged.
- A stale or independently advanced entity prevents the entire conflicting bundle from applying.
- Client prices, balances, values, conditions, ownership results, event IDs, or timestamps are never accepted.

## Scope locks and production gap

`CustodyJournalInfrastructure` enables contract validation only. `Persistence`, `RemoteEndpoints`, economy mutation, analytics dispatch, monetization, and multiplayer economy remain false.

The memory adapter does not survive a server process, coordinate servers, acquire DataStore session locks, compact completed entries, reconcile a durable transaction record, or provide backups. A production adapter must atomically store journal/write-set state, handle retries and session ownership, reconcile transaction status, and prove crash recovery across actual server restarts before any sale, trade, auction, scrap, or other valuable custody mutation is enabled.

The descendant `0.4.5-custody-state-hydration` slice now proves memory-only transaction hydration and evidence-gated status reconciliation around this journal. It does not add DataStore durability or cross-server coordination; see `docs/technical/CUSTODY_STATE_HYDRATION.md`.
