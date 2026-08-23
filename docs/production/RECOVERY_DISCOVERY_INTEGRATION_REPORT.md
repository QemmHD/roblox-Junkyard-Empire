# Recovery-to-Discovery Integration Report

Date: August 22, 2026

Build: `0.5.1-recovery-discovery-integration`

Branch: `codex/crane-collector-discovery-integration`

Base: `a82fd3df15b39a21978e4736c15d015e3bd8682c` (`codex/provenance-ledger-foundation`, draft PR #8 dependency chain)

Implementation commit: `4fd8537dfc0993b7282c3b89284c572230afc6f7`

Status: **TECHNICAL PASS - DRAFT/UNMERGED**

## Objective

Connect a server-generated crane recovery to the existing unique collectible, progressive inspection, and provenance domains without merging the owner-playtest-gated crane/UI branches or adding another persistence layer.

## Completed work

- Added one server-owned integration service that validates and registers the exact immutable `RecoveryResult` with inspection and provenance.
- Added operation, vehicle, and part locks; exact replay; changed-payload conflict detection; and cross-recovery identity collision rejection.
- Added rollback of newly registered inspection state when provenance registration fails, plus exception-safe lock release.
- Added a strict recursively frozen server registration receipt for recovery, owner, source, vehicle, installed-part relationships, and genesis counts.
- Added an optional pre-settlement integration gate to the memory-only `RecoveryService`; integration rejection prevents charge and recovery commit.
- Reused the existing VehicleRecord, PartRecord, RecoveryResult, InspectionProgress/View, and ProvenanceEvent contracts without duplicating authoritative item schemas.
- Preserved progressive projection: initial views are empty; identity/condition, components/health, origin/matching numbers, and exact float/significance appear only after approved server actions.
- Preserved exact `OriginalFloat`, matching identity, instance identity, installed relationships, and genesis lineage through retry and mechanical-repair mutation tests.
- Added no UI, remote, persistence, commerce, production analytics, or Workspace content.

## Automated and Studio validation

- Foundation baseline: 14/14.
- Phase 0 / technical contracts: 90/90.
- Preserved Phase 1 core-domain: 64/64.
- Preserved Master Foundation: 313/313.
- Preserved Phase 2 wreck pools: 142/142.
- Preserved collector discovery: 79/79.
- Preserved provenance ledger: 85/85.
- New recovery/discovery integration checks: 129/129.
- Total real local-file Studio server checks: **916/916**.
- Phase 2 simulations: all three 100,000-recovery gates passed unchanged.
- Creator Output project warnings/errors: **0/0**.
- Rojo build: passed.
- Rojo sourcemap: passed.
- Generated place SHA-256: `0C3D1D226D77E840B32713A3B94D61136E893635CF5AEB47A84CC1012579585B`.
- Filesystem/generated-place Luau mapping: 105/105 scripts.
- Generated RemoteEvents/RemoteFunctions: 0/0.
- Generated mapped Workspace objects: 0.
- Git whitespace, numeric require, unsafe loader, outbound request, TODO/bypass, and secret-pattern scans: clean.

The final run used the Rojo-generated local file `tmp/recovery-discovery-integration-final.rbxlx`. It did not open, overwrite, save, or publish the connected live Junkyard Empire experience.

## Security assertions exercised

- Client-like float, matching-numbers, owner, NaN actor, Infinity actor, and unknown request fields fail before seed use or charge.
- Every generated vehicle and part has a unique authoritative ID and exact installed vehicle/slot relationship.
- Duplicate part IDs, non-finite float/health, changed operation facts, and duplicate vehicle identity fail closed.
- Exact recovery and integration retries neither reroll, recharge, duplicate provenance, nor advance inspection twice.
- Non-owners cannot inspect; prerequisites cannot be skipped.
- Unrevealed floats, matching numbers, generation data, guarantee state, and settlement data are absent from client-safe views.
- Mechanical repair may change health but cannot change permanent float or matching-number identity.
- Integration failure prevents economic settlement; provenance failure removes newly created inspection registration.
- Returned receipts and inspection views are recursively immutable.

## Scope locks and remaining gates

- No real persistence, DataStore, durable atomic settlement, cross-server locking, or reconnect hydration is claimed.
- No RemoteEvent/RemoteFunction or live runtime endpoint exists.
- No terminal, reveal reel, crane rig, physical delivery, final inspection UI, audio/VFX, repair, removal, storage, sale, scrap, restoration, trade, auction, commerce, or multiplayer system was added.
- PR #5 remains draft and requires the owner's physical crane/gameplay playtest.
- The separate winning-style responsive UI/model branch remains draft and requires owner Studio and iPhone visual review.
- The integration must be exercised through the real PR #5 recovery orchestrator before merge; this report validates the domain seam and local generated-place runtime only.

## Next recommended task

Create the smallest owner-reviewable dependency branch that injects PR #5's committed `RecoveryResult` into `RecoveryDiscoveryIntegrationService`, keeping the reveal presentation read-only. Once that combined Studio path passes owner review, implement atomic part removal so the same unique part moves from its installed slot to owned storage without changing float or provenance.
