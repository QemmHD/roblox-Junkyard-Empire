# Custody Snapshot Repository Foundation Report

Date: August 22, 2026

Build: `0.4.6-custody-snapshot-repository`

Branch: `codex/custody-snapshot-repository`

Base / rollback target: `13333b4fac52f83df76cf843880f1d889f9a8bfc` (`codex/custody-state-hydration`, draft PR #11)

Implementation commit: `7025482af2388be78b8fcde15f9ca018b58f346b`

Status: **TECHNICAL PASS - DRAFT/UNMERGED**

## Objective

Replace loose fresh-process test inputs with one bounded authoritative snapshot that proves the baseline vehicle, every installed part, complete baseline lineage, custody journal entry, and transaction record all describe the same operation before any recovery mutation. This remains a server/security slice with no real persistence or player-facing behavior.

## Completed work

- Schema-v1 closed custody snapshot and independent cross-record validator.
- Configured maximum of 64 memory snapshots and 64 installed parts per snapshot.
- Shared canonical value encoder and centralized transaction request fingerprint construction.
- Deep-copy/frozen append-only memory snapshot repository with exact replay and capacity enforcement.
- Exact persisted journal hydration that does not regenerate timestamps.
- Read-only complete-ledger registration and transaction hydration preflights.
- Recovery coordinator that preflights journal, ledger, and transaction before the first hydration mutation.
- Exact journal/ledger/recovery-enabled transfer-service binding checks.
- Pending, recoverable Failed, and Committed restart/reconciliation paths.
- Exact projection validation that preserves permanent floats and rejects unrelated vehicle/part mutation.

## Automated and Studio validation

- Foundation baseline: 14/14.
- Phase 0 / technical contracts: 90/90.
- Preserved Phase 1 core-domain: 64/64.
- Preserved Master Foundation: 313/313.
- Preserved Phase 2 wreck pools: 142/142.
- Preserved collector discovery: 79/79.
- Preserved provenance ledger: 86/86.
- Preserved atomic custody: 154/154.
- Preserved custody journal/recovery: 82/82.
- Preserved custody state hydration/reconciliation: 97/97.
- New custody snapshot/restart checks: 104/104.
- Total real local-file Studio server checks: **1,225/1,225**.
- Phase 2 simulations: all three 100,000-recovery gates passed unchanged.
- Creator Output: expected simulation and runtime-ready lines; zero project warnings/errors.
- Rojo build: passed.
- Rojo sourcemap: passed.
- Generated place SHA-256: `3EFA15CC064D0BFAF5861100C4371F869404DD445DB41AB0D5F4C236F297BD7B`.
- Filesystem/sourcemap/generated-place/Studio source mapping: 123/123/123/123 Luau scripts.
- Generated and Studio RemoteEvents/RemoteFunctions: 0/0.
- Saved Workspace source nodes: 0; local generated Workspace contained only Camera and Terrain.
- Git whitespace, DataStore, commerce, remote construction, unsafe loader, numeric require, outbound-request, production secret-assignment, and TODO/FIXME/HACK scans: clean.

Validation used a Rojo-generated local `.rbxlx`. Nothing was published, and the connected Junkyard Empire experience was not overwritten.

## Fault and security assertions exercised

- Unknown fields, future schema, detached operation, changed baseline owner, missing/extra part, altered destination owner, and stale capture time.
- Permanent-float and mechanical-health mutation in the recovered write set.
- Forged transaction fingerprint, actor, vehicle link, currency projection, Rejected status, unrelated failure, and unsupported journal/transaction status combinations.
- Immutable repository replay, operation replacement, missing/invalid load, total capacity, and invalid configured capacity.
- Read-only journal, ledger, and transaction hydration preflight followed by explicit exact hydration.
- Pending journal capacity, exact journal replay, committed journal hydration without clock regeneration, and conflicting journal evidence.
- Failed/Pending/Committed fresh-process snapshot recovery and reconciliation.
- Exact hydration/reconciliation retry with no duplicate lineage or changed permanent float.
- Journal, ledger immutable identity, and transaction fingerprint conflicts each abort before another target is hydrated.
- Unrelated journal/ledger/transfer wiring and recovery-disabled transfer wiring fail construction.

## Scope locks and limitations

- All repositories and adapters are server-lifetime memory only; there is no DataStore or cross-server/session durability claim.
- Snapshot creation is explicit in tests; there is no production consistent-read capture transaction.
- One snapshot intentionally duplicates baseline and projected records to make validation auditable; production storage layout and compression are not decided.
- No automatic startup enumeration, retry/backoff, quarantine, alerting, compaction, backup, migration, or load-test harness.
- No cross-profile atomic partition move, currency settlement, inventory mutation, sale, scrap, trade, auction, endpoint, UI, analytics dispatch, or live publish.
- Draft PRs #5 and #7 remain separately blocked on the owner's personal crane/interface playtest.

## Next logical safe step

Add a memory-only startup recovery planner that enumerates validated custody snapshots, orders them deterministically, isolates conflicts into a bounded quarantine report, retries independent entries without starvation, and emits only in-memory structured diagnostics. Keep DataStore, endpoints, player economy, and production analytics disabled.
