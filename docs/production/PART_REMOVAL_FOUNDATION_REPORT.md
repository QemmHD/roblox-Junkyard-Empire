# Part Removal Foundation Report

Date: August 22, 2026

Build: `0.4.4-part-removal-foundation`

Branch: `codex/part-removal-foundation`

Base: `8dcf4e1c57100c3881371e86d77c690742bf2a4e` (`codex/atomic-custody-foundation`, draft PR #9)

Implementation commit: `bb60403be3a105d093d172e26e30ada9b51d6763`

Status: **TECHNICAL PASS - DRAFT/UNMERGED**

## Objective

Move one exact discovered PartRecord from an owned wreck's installed slot into owned part storage without cloning it, changing custody, or mutating permanent collector identity. This is a bounded server/domain slice; it does not add physical interaction, UI, a remote, real storage, economy, restoration, or publishing.

## Completed work

- Versioned part-removal state, destination, receipt, and atomic write-set contracts.
- Closed server request and existing transaction-boundary integration.
- Current-owner, discovered-part, vehicle-state, exact vehicle/slot/part, history-capacity, and operation-lock checks.
- Paired append-only `PartRemoved` provenance events with one server timestamp.
- Atomic vehicle projection that clears the slot and appends removal evidence.
- Atomic exact-part projection that moves `Installed` to `Inventory` without changing owner or collectible identity.
- Optional frozen batch-sink write set with fail-before-commit behavior.
- Minimal recursively frozen receipt that omits hidden/authoritative/economic fields.
- Exact replay and changed-part/changed-slot operation conflicts.

## Automated and Studio validation

- Foundation baseline: 14/14.
- Phase 0 / technical contracts: 90/90.
- Preserved Phase 1 core-domain: 64/64.
- Preserved Master Foundation: 313/313.
- Preserved Phase 2 wreck pools: 142/142.
- Preserved collector discovery: 79/79.
- Preserved provenance ledger: 86/86.
- Preserved atomic custody: 154/154.
- New part-removal checks: 149/149.
- Total real local-file Studio server checks: **1,091/1,091**.
- Phase 2 simulations: all three 100,000-recovery gates passed unchanged.
- Creator Output: expected simulation and runtime-ready lines; zero project warnings/errors.
- Rojo build: passed.
- Rojo sourcemap: passed.
- Generated place SHA-256: `6A444B406A0F7714534500729C61099E9B9FA651E3A157A629E9F7C781CECADD`.
- Filesystem/generated-place source mapping: 112/112 Luau scripts.
- Project RemoteEvents/RemoteFunctions: 0/0.
- Saved Workspace source nodes after stopping play: 0.
- Git whitespace, DataStore, commerce, numeric require, unsafe loader, secret-pattern, and new-slice TODO/debug scans: clean.

The final validation used a Rojo-generated local `.rbxlx`. Nothing was published, and the connected Junkyard Empire experience was not overwritten.

## Security assertions exercised

- Client-shaped float, matching-number, owner, price, value, or destination fields fail closed.
- NaN, Infinity, incomplete requests, malformed authoritative records, and request/record identity mismatches fail closed.
- Non-owner, undiscovered, in-transit, wrong-slot, wrong-vehicle, conflicting-lock, and full-history cases append nothing.
- Duplicate generated ItemInstance IDs are rejected and exact vehicle/part installation links are proven.
- In-range float, matching-number, and wear-seed substitutions still conflict with registered immutable identity.
- The exact same part UUID enters only one authoritative location while all unrelated installed links remain unchanged.
- Exact replay duplicates neither event nor removal history; changed part/slot reuse conflicts.
- Event collision, ledger capacity, batch sink failure, and legacy single-event sink leave both histories unchanged.
- A reentrant request conflicts while active, and the locks release for a later valid removal.
- The server-only write set and client receipt both reject unknown or contradictory fields.

## Scope locks and limitations

- Memory-only; no DataStore, restart recovery, cross-server lock, or profile-backed storage capacity.
- Server callers still supply current authoritative records and a server-bound actor; no player endpoint exists.
- Abstract `Inventory` is not yet connected to garage shelves, workbench state, or a visual inventory.
- No physical part interaction, tool prerequisite, animation, sound, VFX, mobile input, or player-facing UI.
- No repair, restoration, sell, keep/display, scrap, currency, analytics dispatch, commerce, trade, or auction behavior.
- Durable atomic settlement of transaction evidence plus both record/event updates remains required before economy use.

## Next logical safe step

Create the smallest reviewed integration of recovery/discovery output with this service so an authoritative recovered wreck and an actually discovered installed part can be resolved from server state and removed through this transaction. Keep any player presentation behind existing owner-gated branches and feature flags.
