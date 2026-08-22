# Provenance Ledger Foundation Report

Date: August 22, 2026

Build: `0.4.2-provenance-ledger-foundation`

Branch: `codex/provenance-ledger-foundation`

Base: `980511ad56699797c5aaccb294e998e8edafe846` (`codex/collector-discovery-foundation`, draft PR #6)

Implementation commit: `22dff4d8cb33f9d94d0a399b88f806128bfccae7`

Status: **TECHNICAL PASS - DRAFT/UNMERGED**

## Objective

Continue safe core engineering while the separate crane recovery and interface/model polish branches remain owner-playtest dependent. This slice adds only a validated append-only provenance ledger and generated creation lineage. It does not modify, merge, or publish the Studio-sensitive work.

## Completed work

- Schema-v1 typed provenance events for creation, original discovery, and ownership transfer.
- Closed-field/context validation, strict entity IDs, chain sequence, previous-event links, timestamp order, owner continuity, and bounded history length.
- Deterministic genesis event IDs and complete event bodies for every generated vehicle and part.
- RecoveryResult schema v2 with exhaustive record-to-event linkage validation.
- Memory-only ledger registration, immutable event/history lookup, exact retry replay, changed-payload rejection, and globally unique event IDs.
- Server-owned timestamps, actors, owners, event IDs, sequence, and previous-event resolution.
- Record projections for first discovery and custody history without changing permanent collector identity.
- Fail-before-commit behavior for invalid state, event-ID collision, capacity exhaustion, and sink failure.
- Guardrails that reject independent transfer of an installed part and reject a vehicle transfer while installed-part references remain.
- No event rewrite or deletion API.

## Automated and Studio validation

- Foundation baseline: 14/14.
- Phase 0 / technical contracts: 90/90.
- Preserved Phase 1 core-domain: 64/64.
- Preserved Master Foundation: 313/313.
- Preserved Phase 2 wreck pools: 142/142.
- Preserved collector discovery: 79/79.
- New provenance-ledger checks: 85/85.
- Total real local-file Studio server checks: **787/787**.
- Phase 2 simulations: all three 100,000-recovery gates passed unchanged.
- Creator Output: expected simulation and runtime-ready lines; zero project warnings/errors.
- Rojo build: passed.
- Rojo sourcemap: passed.
- Generated place SHA-256: `3707744E8592DDA503537893DAA96987884F6F50EB7A7C79E538E071A97C91FA`.
- Filesystem/generated-place source mapping: 101 Luau scripts.
- Generated RemoteEvents/RemoteFunctions: 0/0.
- Git whitespace, unsafe loader, numeric require, DataStore, commerce, outbound-post, TODO/bypass, and secret scans: clean.

The validation run used a Rojo-generated local `.rbxlx`, not the live experience. Nothing was published, and the connected Junkyard Empire experience was not overwritten.

## Security assertions exercised

- Unknown event fields and context cannot smuggle client-like values.
- Event IDs, sequence, timestamps, previous links, and prior owner cannot be caller supplied.
- Detached history IDs and missing/duplicate/unrelated event bodies invalidate a generated recovery.
- Exact discovery and transfer retries return the original result without duplicate history or owner count.
- Reused operations with changed payload, stale records, wrong expected owners, and unauthorized actors fail closed.
- Sink failure, history-capacity exhaustion, and event-ID collision leave ledger state unchanged.
- OriginalFloat remains exact through part discovery.
- Installed parts and vehicles containing installed-part references cannot be transferred through a partial custody operation.
- Returned events, records, and histories are recursively frozen.

## Scope locks and limitations

- No client code, UI, remote, or player-facing runtime.
- No real persistence, DataStore, cross-server coordination, or migration of saved provenance.
- No live economy, sale, scrap, repair, restoration, trade, auction, commerce, or analytics dispatch.
- No whole-vehicle custody bundle transaction yet; unsafe partial transfers are rejected.
- No provenance display, market premium, population rank, or world-record index.
- No live Roblox publish.
- Draft PRs #5 and #7 remain unmerged for the owner's personal crane-loop/interface playtest.

## Next logical safe step

Build the atomic vehicle-plus-installed-parts custody operation on top of the existing transaction boundary, or add memory-adapter provenance hydration/recovery tests without enabling real persistence. Keep the work server-only and isolated from the owner-playtest branches.
