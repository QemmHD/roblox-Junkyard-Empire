# Crane Recovery Loop Adapter Validation Report

Date: August 22, 2026

Build: `0.5.3-crane-recovery-loop-adapter`

Branch: `codex/crane-recovery-loop-adapter`

Dependency checkpoint: merge commit `c935ecf` combining the owner-gated crane slice with draft PR #18's connected recovery loop

Implementation commit: `0975ec76ba1b11ab8edb919527cf959468784563`

Status: **TECHNICAL PASS - DRAFT/UNMERGED - OWNER PLAYTEST REQUIRED**

## Objective

Bind the existing crane recovery experience to the authoritative unique vehicle/part, delivery, progressive discovery, provenance, and exact-part movement loop without rebuilding domain contracts, publishing the live experience, or adding persistence, commerce, restoration, selling, auctions, towing, or multiplayer.

## Completed work

- Injected the existing `RecoveryPartLoopService` into the Phase 3 server runtime.
- Registered each exact committed `RecoveryResult` before the recovery charge and presentation commit.
- Required authoritative delivery of the same active vehicle before the crane presentation advances.
- Reused one server-created delivery operation across normal and recovery/failsafe callbacks.
- Redacted undiscovered condition, mileage, history, appraisal, quick-sell value, float, and matching-number facts from presentation views.
- Added deliberate unknown/inspection-required interface states and disabled the legacy uninspected Quick Sell path.
- Preserved progressive walkaround, component, serial, collector-measurement, provenance, and exact-part-removal behavior in the connected server loop.
- Prevented a fully stored or sold recovery operation from reopening intake or rerolling another award.
- Kept the current owner-review crane, yard, temporary proxy vehicles, and interface reversible and draft-only.

## Automated and Studio validation

- Foundation baseline: 14/14.
- Phase 0 technical contracts: 90/90.
- Phase 1 core domain: 64/64.
- Master Foundation: 313/313.
- Phase 2 wreck pools and simulations: 142/142.
- Collector discovery: 79/79.
- Provenance ledger: 86/86.
- Atomic custody: 154/154.
- Part removal: 149/149.
- Recovery/discovery integration: 130/130.
- Recovery/part-loop integration: 175/175.
- Phase 3 crane vertical slice: 135/135.
- Crane recovery loop adapter: 109/109.
- Total local-file Studio server checks: **1,640/1,640**.
- Phase 2 simulations: all three 100,000-recovery gates passed unchanged.
- Studio Output unexpected warnings/errors: **0/0**.
- Rojo deterministic build and sourcemap check: passed.
- Final generated and source-sync place SHA-256: `B860AC2189EFC48168AEEA5FE6C5C8F54D15F48F57C376ED4F01630F8CCAA4CD`.
- Filesystem/sourcemap Luau parity: 140/140 files.
- Current Luau source: 15,858 lines across 140 files.
- Edit-time generated place: only `Camera` and `Terrain` under Workspace.
- Edit-time generated place: no saved `JunkyardEmpirePhase3Runtime`, no saved `JunkyardEmpireRemotes`, and 0 remotes.
- Runtime remote creation: exactly the reviewed `RecoveryIntent` and `RecoveryState` pair.
- Git whitespace/conflict, numeric require, unsafe loader, credential, hardcoded-user, remote-construction, DataStore, commerce, and Workspace-pollution reviews: no unexpected findings.

The validated run targeted the disposable Rojo-generated local place `tmp/crane-loop-adapter-dev6.rbxlx`. The connected live Junkyard Empire place was not modified, saved, merged, or published.

## Security and invariant assertions exercised

- Client input cannot supply wreck, generation seed, delivery operation, vehicle/part identity, owner, state, float, float bounds, condition, matching numbers, valuation, or disposition result.
- Registration rejection occurs before charge and client intake.
- Delivery rejection cannot advance presentation or authoritative state.
- Delivery retry reuses the same server operation and cannot duplicate the award.
- One committed recovery carries the exact generated vehicle and part bundle into the active loop.
- Vehicle/part/slot relationships and genesis provenance remain exact.
- `OriginalFloat` remains within definition bounds and unchanged through delivery, discovery, mechanical mutation, and removal.
- Unrevealed generated facts are absent from client-safe presentation and inspection projections.
- Progressive actions reveal only their authorized facts.
- Non-owner inspection and in-transit inspection fail closed.
- Removal moves the same exact discovered item to one authoritative location without cloning it.
- Store replay cannot consume a second storage slot.
- Reusing a completed recovery operation cannot reopen intake, consume another seed, or reroll a wreck.
- Malformed IDs, changed replay payloads, invalid server operation generation, duplicate identities, and conflicting operations fail closed.

## Remaining gates

- The current temporary disposition panel still opens after crane delivery; the progressive inspection projection is not yet wired to a player-facing endpoint/UI.
- Quick Sell is intentionally locked until inspected value and sale authority are connected.
- The crane timing, camera, controls, visual proxies, sound, feedback, UI composition, and subjective gameplay feel still require owner Studio review.
- Physical iPhone testing is still required for readability, touch targets, input flow, performance, and reduced-motion behavior.
- No production persistence, commerce, live analytics, or production publish is approved.
- The branch and PR must remain draft and unmerged until owner review.

## Next recommended task

Add the smallest server-authoritative progressive inspection intent and client-safe projection to the existing reviewed remote boundary. Let the player approach the delivered wreck and reveal only earned facts, then connect exact-part removal as the following bounded slice. Do not begin restoration until that acquisition/discovery path is stable and owner-tested.
