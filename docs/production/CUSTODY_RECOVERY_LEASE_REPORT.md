# Custody Recovery Lease Foundation Report

Date: August 22, 2026

Build: `0.4.8-custody-recovery-lease`

Branch: `codex/custody-recovery-lease`

Base / rollback target: `1cad2a7e6d50bbc4b34d58be5c4b2c6666a3e778` (`codex/custody-startup-recovery-planner`, draft PR #13)

Implementation commit: `01627d3c6f034d78dfe97ab2803effca4f9f59b4`

Status: **TECHNICAL PASS - DRAFT/UNMERGED**

## Objective

Prevent overlapping memory-domain recovery runs, support exact-token cooperative cancellation, and resume a bounded operation window without enabling automatic startup, durable persistence, player endpoints, or live systems.

## Completed work

- Closed schema-v1 lease and cursor contracts with strict validators and immutable reads.
- Monotonic bounded epochs, one active lease, stale-token rejection, idempotent cancellation, and safe release behavior.
- Operation-ID cursor checkpoints before work and after each considered operation, including changed-index resume behavior.
- Schema-v2 startup recovery reports with lease, cancellation, operation-budget, and cursor evidence while quarantine stays schema v1.
- Circular deterministic execution with sorted report entries and no loss of the existing retry/quarantine behavior.
- Adversarial release coverage for enumeration failures, run substitution, malformed acquired leases, cancellation, and executor paths.

## Automated and Studio validation

- Preserved checks before this branch: **1,305/1,305**.
- New custody recovery lease/cursor checks: **66/66**.
- Total real local-file Studio server checks: **1,371/1,371**.
- Phase 2 simulations: all three 100,000-recovery gates passed unchanged.
- Creator Output: expected simulation and runtime-ready lines; zero project warnings/errors.
- Rojo build: passed.
- Rojo sourcemap: passed.
- Generated place SHA-256: `A561B7AD847273D6463D08AB407C884550A38571E1346AD9F3C0C74C4E80E5A7`.
- Filesystem/sourcemap/generated-place source mapping: **133/133/133** Luau scripts; Studio executed the newly mapped lease suite.
- Generated RemoteEvents/RemoteFunctions: **0**; remote-construction scan: clean.
- Saved Workspace source nodes: **0**; the project maps only the two script roots.
- Git whitespace, DataStore, commerce, remote construction, unsafe loader, numeric require, outbound-request, production secret-assignment, and TODO/FIXME/HACK source scans: clean. Numeric user IDs found by the broader scan are test fixtures only.

Validation used a Rojo-generated local `.rbxlx`. Nothing was published, and the connected Junkyard Empire experience was not overwritten.

## Fault and security assertions exercised

- Overlapping acquire, wrong run, stale epoch, inactive release/cancel, epoch exhaustion, malformed IDs, clock rewind, and immutable cursor reads.
- Cooperative cancellation before work and between operations, exact resume order, missing cursor target, circular window continuation, and index mutation.
- Malformed/unknown lease and cursor fields, cancellation timestamp inconsistency, epoch-zero forged progress, and tampered report lease/budget/cursor state.
- Repository failure and invalid index release, run-ID substitution release, malformed acquired-token release, and incomplete lease-store rejection.
- All previous snapshot, hydration, journal, custody, provenance, collector-float, probability, transaction, ownership, and permanent-float tests remained green.

## Scope locks and limitations

- The planner remains explicitly invoked in tests; no production startup hook exists.
- Lease, cursor, attempts, reports, and quarantine are server-lifetime memory only.
- Separate planners coordinate only when composition supplies the same server-owned lease store.
- There is no cross-server MemoryStore/DataStore lease, TTL/heartbeat, durable resume, operator endpoint, alerts, load test, or shutdown hook.
- No remote, player UI, currency settlement, sale, scrap, trade, auction, repair, restoration, commerce, or live publish.
- Phase 3 crane/interface branches remain draft and owner-playtest gated.

## Next logical safe step

Stop extending recovery infrastructure. Build the smallest server-domain integration that carries the committed Phase 3 crane RecoveryResult into the existing unique vehicle/part and progressive collector-discovery contracts, with a client-safe projection that omits unrevealed facts.
