# Custody Journal and Recovery Foundation Report

Date: August 22, 2026

Build: `0.4.4-custody-journal-recovery`

Branch: `codex/custody-journal-recovery`

Base / rollback target: `8dcf4e1c57100c3881371e86d77c690742bf2a4e` (`codex/atomic-custody-foundation`, draft PR #9)

Implementation commit: `8156fb51eaf27a800a8ab43674cf7ccf9ffedf65`

Status: **TECHNICAL PASS - DRAFT/UNMERGED**

## Objective

Add a bounded write-ahead journal and recovery contract for complete vehicle-plus-installed-part custody bundles. This is an independent server/security slice that can be validated without the owner's crane/UI playtest. It does not add a sale, reward, remote, UI, DataStore, production behavior, or live publish.

## Completed work

- Schema-v1 closed journal entry and status contracts.
- Closed validation of embedded write sets, operation linkage, status, and monotonic timestamps.
- Bounded memory adapter with exact stage replay, changed-operation conflict, authenticated commit acknowledgement, immutable reads, and pending indexing.
- Journal staging and acknowledgement centralized inside the provenance ledger to prevent split adapter wiring.
- Full-bundle recovery for unapplied pending entries and fresh-ledger hydration from committed entries.
- Exact recognition of already-applied bundles after acknowledgement failure.
- All-entity preflight that rejects partial or divergent recovery before mutation.
- Batch recovery summaries that continue across independent entries when one conflicts.
- Global duplicate event-ID rejection inside custody write sets.
- Feature/version gate updated without enabling gameplay or platform integrations.

## Automated and Studio validation

- Foundation baseline: 14/14.
- Phase 0 / technical contracts: 90/90.
- Preserved Phase 1 core-domain: 64/64.
- Preserved Master Foundation: 313/313.
- Preserved Phase 2 wreck pools: 142/142.
- Preserved collector discovery: 79/79.
- Preserved provenance ledger: 86/86.
- Preserved atomic custody: 154/154.
- New custody journal/recovery checks: 82/82.
- Total real local-file Studio server checks: **1,024/1,024**.
- Phase 2 simulations: all three 100,000-recovery gates passed unchanged.
- Creator Output: expected simulation, direct-test, and runtime-ready lines; zero project warnings/errors.
- Rojo build: passed.
- Rojo sourcemap: passed.
- Generated place SHA-256: `33C7AC162821DF1C8DC0C2AF6DB817CF0B96FA4B59D7858A5D724C9A5A906C1A`.
- Filesystem/sourcemap/generated-place source mapping: 112/112/112 Luau scripts.
- Generated and Studio RemoteEvents/RemoteFunctions: 0/0.
- Saved Workspace source nodes: 0; local generated Workspace contained only Camera and Terrain.
- Git whitespace, DataStore, commerce, remote construction, unsafe loader, numeric require, outbound-request, production secret-assignment, and TODO/FIXME/HACK scans: clean.

Validation used a Rojo-generated local `.rbxlx`. Nothing was published, and the connected Junkyard Empire experience was not overwritten.

## Recovery and security assertions exercised

- Exact journal stage/commit retry is idempotent; changed payload reuse conflicts.
- Commit acknowledgement requires the complete exact write set, not only an operation ID.
- Pending and committed entries hydrate a fresh baseline ledger without changing permanent part floats.
- An acknowledgement outage after ledger commit leaves a recoverable pending entry; recovery recognizes the already-applied complete bundle and does not duplicate it.
- A divergent part history rejects the entire affected bundle before its vehicle or other parts change.
- Batch recovery continues to an independent valid bundle after recording a separate conflict.
- Journal reads, pending indexes, and recovery summaries are recursively immutable.
- Total-entry and pending-entry capacities are bounded and validated.
- Duplicate event IDs, malformed entries, invalid timestamps/status, unknown fields, malformed operations, and journal-less direct application fail closed.

## Scope locks and limitations

- The adapter is server-lifetime memory only; there is no DataStore or cross-server/session durability claim.
- No journal compaction, backup, stale-session takeover, multi-server compare-and-swap, or production retry scheduler.
- A same-process `TransactionBoundary` record can remain `Failed` after a simulated acknowledgement outage even after journal recovery; a future durable transaction adapter must reconcile transaction and journal state together.
- No currency, sale, inventory movement, escrow, scrap, trade, auction, repair, restoration, endpoint, UI, analytics dispatch, or live publish.
- Draft PRs #5 and #7 remain separately blocked on the owner's personal crane/interface playtest.

## Next logical safe step

Add a memory-only authoritative repository/hydration boundary that loads baseline vehicle/part records plus journal entries into a fresh ledger and validates transaction reconciliation, still without enabling DataStore or player-facing economy. Another safe alternative is independent content/definition validation while the persistent adapter design remains reviewable.
