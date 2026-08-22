# Custody Startup Recovery Planner Foundation Report

Date: August 22, 2026

Build: `0.4.7-custody-startup-recovery`

Branch: `codex/custody-startup-recovery-planner`

Base / rollback target: `f1e07a62e70385346ce27033c0d1aaab57062503` (`codex/custody-snapshot-repository`, draft PR #12)

Implementation commit: `25bdc3324726d30b59c8d5ab048682d4ae5aaf9a`

Status: **TECHNICAL PASS - DRAFT/UNMERGED**

## Objective

Prove that a bounded startup orchestrator can enumerate independent custody snapshots deterministically, retry transient failures without a tight loop, quarantine permanent or exhausted failures, continue after a bad operation, and produce auditable in-memory reports. No automatic server startup or durable system is enabled.

## Completed work

- Schema-v1 closed startup recovery report, report entry, and quarantine record contracts.
- Configured operation/run/attempt/report/quarantine bounds and explicit retryable error classification.
- Validated, sorted, frozen snapshot operation index.
- Deterministic round-robin selection when the per-run budget is below the index size.
- One-attempt-per-explicit-run transient retry accounting.
- Immediate permanent-failure and third-transient-failure quarantine.
- Quarantine skip behavior that never reruns a quarantined operation.
- Per-operation exception/malformed-result normalization without starvation.
- Frozen in-memory report and quarantine views with exact aggregate validation.
- Completion-clock degradation that preserves the run report after work completed.
- Real two-vehicle committed-snapshot recovery and exact replay through the complete journal/ledger/transaction stack.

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
- Preserved custody snapshot/restart: 104/104.
- New custody startup recovery planner checks: 80/80.
- Total real local-file Studio server checks: **1,305/1,305**.
- Phase 2 simulations: all three 100,000-recovery gates passed unchanged.
- Creator Output: expected simulation and runtime-ready lines; zero project warnings/errors.
- Rojo build: passed.
- Rojo sourcemap: passed.
- Generated place SHA-256: `E6C2BE9B3EF90D6D8A11E3F8895AAF64D2B11F85CEEFAE0992962F31383CC848`.
- Filesystem/sourcemap/generated-place/Studio source mapping: 128/128/128/128 Luau scripts.
- Generated and Studio RemoteEvents/RemoteFunctions: 0/0.
- Saved Workspace source nodes: 0; local generated Workspace contained only Camera and Terrain.
- Git whitespace, DataStore, commerce, remote construction, unsafe loader, numeric require, outbound-request, production secret-assignment, and TODO/FIXME/HACK scans: clean.

Validation used a Rojo-generated local `.rbxlx`. Nothing was published, and the connected Junkyard Empire experience was not overwritten.

## Fault and security assertions exercised

- Unsorted, duplicate, invalid, oversized, throwing, and failed repository enumeration.
- Deterministic sorted reports and round-robin access to operations outside a reduced first-run budget.
- Immediate conflict quarantine, transient persistence deferral, executor exception normalization, third-failure quarantine, and later quarantine skip.
- Continued execution of later operations after a permanent conflict or thrown executor.
- Exact retry/replay after transient recovery and no duplicate lineage.
- Unknown report/quarantine fields, forged counts, unsorted entries, success-with-error, and fake skipped deferral.
- Invalid/reused run ID, report capacity, invalid configured bounds, missing reports, start clock outage, and completion clock degradation.
- Two distinct committed vehicle/installed-part snapshots restored in deterministic order with correct destination owners and unchanged permanent floats.

## Scope locks and limitations

- The planner is invoked explicitly only in tests; no production startup hook exists.
- Attempts, reports, quarantine, and round-robin cursor are server-lifetime memory only.
- There is no cross-server lease/leader election, time-based backoff/jitter, cancellation, shutdown resume, or operator quarantine release.
- There is no DataStore, consistent snapshot capture transaction, retry-budget integration, alerting, analytics dispatch, or load testing.
- No currency settlement, inventory partition move, sale, scrap, trade, auction, endpoint, UI, commerce, or live publish.
- Draft PRs #5 and #7 remain separately blocked on the owner's personal crane/interface playtest.

## Next logical safe step

Add a memory-only recovery lease/epoch contract that prevents overlapping planner runs, supports explicit cancellation between operations, and records resumable cursor state without enabling DataStore or automatic startup. Keep all player and economy surfaces disabled.
