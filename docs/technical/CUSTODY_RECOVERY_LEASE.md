# Custody Recovery Lease

Status: **Validated memory-only coordination on an isolated draft branch. It is not wired to automatic startup, DataStore, endpoints, or production analytics.**

## Explorer structure

```text
ReplicatedStorage
  Shared
    Config
      CustodyRecoveryLeaseConfig
    Types
      CustodyRecoveryLeaseTypes
    Validation
      CustodyRecoveryLeaseValidator

ServerScriptService
  Server
    Adapters
      MemoryCustodyRecoveryLeaseStore
    Services
      CustodyStartupRecoveryPlanner
    Tests
      CustodyRecoveryLeaseTest
```

## Exclusive epoch token

The server-owned store permits one active recovery lease. A successful acquire creates a positive monotonically increasing epoch bound to one server-generated run operation ID. A second acquire conflicts before repository enumeration or hydration. Release, cancellation, and checkpoint calls must present the exact active run ID and epoch; stale or substituted tokens fail closed.

The planner always attempts to release a valid acquired token after execution, including executor failure, repository failure, cancellation, malformed execution results, and valid-token lease validation/run-link rejection. The slice is still memory-only, so server termination clears the store.

## Cooperative cancellation

Cancellation is an idempotent request, not an asynchronous interruption. The planner checks it before each independent snapshot operation. Work already executing completes and is checkpointed; the next operation does not start. A cancelled schema-v2 report records the partial considered count and retained resume cursor.

No client endpoint exists. A future operator or shutdown coordinator must hold the exact server-side token and remain behind authorization, rate, and audit controls.

## Resumable operation cursor

The cursor stores the next operation ID rather than an array index. Each run validates and sorts the current repository index, begins at the first ID greater than or equal to the saved target, wraps once, and checkpoints after every considered operation. If the exact target disappears, the next sorted surviving ID is selected; additions and removals cannot corrupt an index offset.

Cursor reads are frozen and closed-schema. Epoch zero is the only initial state and cannot contain operation progress. Every non-empty report retains a next-operation cursor, including a fully completed circular window.

## Report compatibility

`StartupRecoveryReport` advances to schema v2 with `leaseEpoch`, `cancelled`, `operationBudget`, `cursorBeforeOperationId`, and `cursorAfterOperationId`. `QuarantineRecord` remains schema v1 because its shape did not change. Mechanical state, ownership, part identity, provenance, and permanent `originalFloat` are never rewritten by lease coordination.

## Scope locks

The feature flag enables domain validation only. There is no DataStore or MemoryStore adapter, cross-server leader election, automatic startup invocation, client remote, player UI, economy mutation, commerce, analytics dispatch, durable cursor, durable quarantine, or live publish.

The next safe development direction is committed crane recovery -> unique vehicle/parts -> progressive inspection projection. More persistence depth is deliberately deferred until that gameplay integration demonstrates a concrete invariant need.
