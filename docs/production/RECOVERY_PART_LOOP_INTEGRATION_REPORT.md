# Recovery, Discovery, and Part-Removal Integration Report

Date: August 22, 2026

Build: `0.5.2-recovery-discovery-part-removal`

Branch: `codex/recovery-discovery-part-removal`

Dependency checkpoint / rollback target: `b88dba292f9c5f9b754ee94d12be2240552e2dcd`

Implementation commit: `cb3b6b02c94e636d5660651ba8c54b4e592d0bf8`

Status: **TECHNICAL PASS - DRAFT/UNMERGED**

## Objective

Connect the existing authoritative recovery, progressive collector discovery, provenance, and exact-part removal contracts into one active server-memory gameplay path without merging owner-gated crane/UI branches or adding persistence, commerce, or another infrastructure layer.

## Completed work

- Added one server-owned active-wreck service for committed recovery registration, delivery `InTransit` to `Stored`, owner-gated inspection, progressive discovery, exact part removal, and current client projections.
- Reused the existing `RecoveryResult`, `VehicleRecord`, `PartRecord`, inspection, provenance, transaction, and part-removal contracts instead of duplicating authoritative schemas.
- Added strict delivery intents and schema-v1 frozen delivery receipts with exact replay and changed-payload conflict rejection.
- Added a pre-inspection commit hook so vehicle and part discovery evidence commits before inspection progress.
- Added a closed schema-v1 discovery write set and atomic all-installed-parts ledger append with fail-before-commit batch durability semantics.
- Preserved exact vehicle, part, slot, float, matching-number, wear, owner, and provenance relationships through discovery and removal.
- Reconciled inspection projections after removal so an empty slot exposes no stale part identity or hidden collector data.
- Added operation/vehicle/part locks, collision rejection, malformed and non-finite input rejection, exact replay, immutable server snapshots, and reentrant-conflict coverage.
- Added no UI, remote endpoint, DataStore, commerce, live economy, production analytics, or Workspace content.

## Automated and Studio validation

- Foundation baseline: 14/14.
- Phase 0 / technical contracts: 90/90.
- Preserved Phase 1 core domain: 64/64.
- Preserved Master Foundation: 313/313.
- Preserved Phase 2 wreck pools: 142/142.
- Preserved collector discovery: 79/79.
- Preserved provenance ledger: 86/86.
- Preserved atomic custody: 154/154.
- Preserved part removal: 149/149.
- Preserved recovery/discovery integration: 129/129.
- New recovery/part-loop integration checks: 172/172.
- Total real local-file Studio server checks: **1,392/1,392**.
- Phase 2 simulations: all three 100,000-recovery gates passed unchanged.
- Creator Output project warnings/errors: **0/0**.
- Rojo build and sourcemap: passed.
- Deterministic build and source-sync place hashes matched.
- Generated place SHA-256: `CEB7E88D8BC8C94D6AF7C2E00CDA2BBA8EA5738174553D622B000284D8034F3D`.
- Filesystem/generated-place Luau mapping: 123/123 scripts.
- Current Luau source: 13,192 lines across 123 files.
- Generated project RemoteEvents/RemoteFunctions: 0/0.
- Generated mapped Workspace objects: 0.
- Git whitespace, numeric require, remote construction, DataStore, commerce, unsafe loader, outbound request, TODO/debug/bypass, and credential-pattern scans: clean.

The validated run targeted the Rojo-generated local file `tmp/recovery-part-loop-dev.rbxlx`. It did not modify, save, merge, or publish the connected live Junkyard Empire experience.

## Security and invariant assertions exercised

- Client-like owner, float, matching-numbers, condition, value, and unknown fields cannot enter authoritative delivery, discovery, or removal contracts.
- NaN, Infinity, malformed IDs, duplicate item identities, incomplete part bundles, and detached slot relationships fail closed.
- Vehicle and part identity remain unique across registration and exact retries.
- `OriginalFloat` stays within definition bounds and is unchanged by delivery, discovery, mechanical mutation, or part removal.
- Unrevealed component, origin, matching-number, and float facts remain absent from client-safe views.
- Only the authoritative owner can deliver, inspect, discover, or remove.
- A discovery sink failure commits no part event and no inspection revision; recovery is retryable.
- Duplicate event IDs and conflicting reentrant operations commit no partial state.
- A removed part is the same exact instance in one new location; it is not cloned and cannot remain installed simultaneously.
- Exact retries do not recharge, reroll, duplicate discovery, duplicate removal, or append provenance twice.
- Returned receipts, views, and server-state snapshots are recursively immutable.

## Scope locks and remaining gates

- Delivery, active state, and transaction adapters remain development-memory only; durable restart recovery and cross-server settlement are not claimed by this slice.
- No runtime endpoint exists, so a client cannot invoke these services yet.
- No final terminal, reveal reel, crane rig, physical delivery, inspection UI, audio/VFX, repair, restoration, sale, scrap, trade, auction, commerce, or multiplayer behavior was added.
- PR #5, PR #7, and PR #14 remain draft and require owner Studio/phone review.
- This branch must remain draft and unmerged until its dependency shape and the later presentation adapter are reviewed.

## Next recommended task

Create the smallest server adapter that hands PR #5's already committed recovery into this active loop and calls `completeDelivery` only when the crane orchestrator reaches its authoritative delivery checkpoint. Keep the client reveal read-only and use the existing inspection projection. Then run owner Studio and physical-iPhone testing before merging any presentation-sensitive combination.
