# Custody Startup Recovery Planner

Status: **Validated memory-only orchestration on an isolated draft branch. It is not wired to automatic server startup, DataStore, endpoints, or production analytics.**

## Explorer structure

```text
ReplicatedStorage
  Shared
    Config
      CustodyRecoveryPlannerConfig
    Types
      CustodyRecoveryPlannerTypes
    Validation
      CustodyRecoveryPlannerValidator

ServerScriptService
  Server
    Adapters
      MemoryCustodySnapshotRepository
    Services
      CustodySnapshotHydrationService
      CustodyStartupRecoveryPlanner
    Tests
      CustodyStartupRecoveryPlannerTest
```

## Bounded run model

The planner asks the repository only for operation IDs. It validates the returned array, rejects invalid or duplicate IDs, caps it at 64, sorts it, and then loads each selected snapshot through the already validated hydration service. It never accepts snapshot bodies or priority from a client.

Default bounds are:

- 64 indexed operations;
- 64 considered operations per run;
- 3 attempts per unresolved operation;
- 64 immutable in-memory reports; and
- 64 quarantined operations.

All defaults are configuration, not claims about production DataStore throughput.

## Determinism and fairness

Repository insertion or enumeration order does not affect processing. IDs are sorted before selection and report entries remain sorted.

When `MaxOperationsPerRun` is lower than the listed count, a deterministic round-robin cursor advances by the selected window size. A stable listed operation therefore becomes eligible within a bounded number of explicit runs even when earlier IDs replay, defer, or remain quarantined. This prevents the first lexicographic window from starving later vehicles.

## Failure classification

One attempt is made per selected unresolved operation per explicit run.

Retryable failures are:

- `PERSISTENCE_UNAVAILABLE`;
- `RECOVERY_REQUIRED`;
- `INTERNAL_FAILURE`; and
- `RATE_LIMITED`.

They become `Deferred` until the third failed attempt, then enter quarantine. Validation, authorization, invalid state, conflict, not found, migration, unsupported schema, duplicate operation, and other known non-transient failures quarantine immediately. A thrown executor or malformed executor response is normalized to `INTERNAL_FAILURE`.

The loop continues after every per-operation failure. One conflict or exception cannot prevent a later selected operation from running.

## Quarantine

Quarantine is bounded, append-only in memory, and keyed by operation ID. It records only the attempt count, known error code/message key, and quarantine time. Later runs emit a `Quarantined` entry with `attempted=false` and do not invoke recovery again.

There is deliberately no automatic clear, delete, or client override. Production work must define an audited operator repair/release procedure before durable quarantine can be enabled.

## Recovery report

Each successful planner invocation now stores and returns one deeply frozen schema-v2 report with:

- unique server-generated run ID;
- the acquired lease epoch;
- start and completion times;
- a `clockDegraded` marker if only the completion clock failed;
- cooperative cancellation state, the configured operation budget, and cursor before/after evidence;
- bounded aggregate counts; and
- one sorted closed entry per considered operation.

The validator recomputes every aggregate count from the entries. Unknown fields, invalid IDs/codes, unsorted or duplicate entries, success-with-error, skipped deferred work, and count tampering fail closed. A reused run ID or exhausted report capacity fails before recovery execution.

Completion-clock failure does not erase completed recovery evidence: the report uses the start time as its completion time and marks degradation. Start-clock or run-ID failure occurs before enumeration or recovery.

## Scope locks and production gap

`CustodyStartupRecoveryInfrastructure` and `CustodyRecoveryLeaseInfrastructure` enable memory-domain tests only. `Persistence`, `RemoteEndpoints`, acquisition, economy mutation, analytics dispatch, monetization, and multiplayer economy remain false.

This slice does not provide automatic startup wiring, a cross-server leader/lease, durable attempts/reports/quarantine, time-based backoff, jitter, cancellation, shutdown coordination, operator tooling, alerts, metrics export, snapshot capture atomicity, DataStore budgets, or load tests. Those remain required before valuable custody recovery can run in production.
