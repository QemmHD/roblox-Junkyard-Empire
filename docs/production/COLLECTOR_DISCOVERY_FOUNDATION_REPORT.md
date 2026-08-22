# Collector Discovery Foundation Report

Date: August 22, 2026

Build: `0.4.1-collector-discovery-foundation`

Branch: `codex/collector-discovery-foundation`

Base: `1760af753bd479d1b69f0075e7b156068b0826c9` (`main`, merged Phase 2)

Implementation commit: `ee88aef8ca6eb8afd3c7d22d1962c9a6424e83f9`

Status: **TECHNICAL PASS - DRAFT/UNMERGED**

## Objective

Continue safe core engineering while the separate Phase 3 crane recovery PR waits for the owner's personal playtest. This slice adds only server/domain collector-discovery infrastructure. It does not merge, modify, or publish PR #5.

## Completed work

- Versioned inspection graph with nine fact groups and seven configurable semantic actions.
- Validation for graph identity, references, reachability, roots, cycles, and notable-tag filters.
- Separate schema-v1 inspection progress and client-view contracts.
- Exact permanent-float metrics: definition bounds, allowed range, distance from minimum, normalized float, 0-100 percentile, absolute condition band, and configurable range-position rarity heuristic.
- Owner-authorized recovery registration and memory-only inspection lifecycle.
- Idempotent begin/action retries and strict prerequisite enforcement.
- Progressive client-safe projections for identity, condition, mileage, history, value range, component inventory/health, origin/matching numbers, and collector identity.
- Recursive immutability and explicit redaction of server RNG, guarantee, settlement, and unrevealed values.
- Cleanup for player sessions and exact-audit recovery removal.

## Automated and Studio validation

- Foundation baseline: 14/14.
- Phase 0 / technical contracts: 90/90.
- Preserved Phase 1 core-domain: 64/64.
- Preserved Master Foundation: 313/313.
- Preserved Phase 2 wreck pools: 142/142.
- New collector-discovery checks: 79/79.
- Total real Studio server checks: **702/702**.
- Phase 2 simulations: all three 100,000-recovery gates remained unchanged and passed.
- Creator Output: the three expected Phase 2 simulation lines and one runtime-ready line; no project warning/error.
- The Studio engine log also contained local-file `universeId=0` service responses and an editor OTA lock notice because the owner's connected experience remained open in a second Studio window. These were editor/environment messages, not game-script Output.
- Rojo build: passed.
- Rojo sourcemap: passed.
- Generated place SHA-256: `CEE68AEAC8753CB9F55B2F87887929241FD18E2BA4FD9CC5D6628B8059B7572A`.
- Filesystem/generated-place source count: 95/95.
- Generated RemoteEvents/RemoteFunctions: 0/0.
- DataStore, commerce, remote construction, nondeterministic RNG, dynamic numeric require, outbound-post, MessagingService, MemoryStore, secret-pattern, TODO/bypass, and Git-whitespace scans: clean. Test fixtures containing the literal word `secret` were reviewed and are negative validation cases only.

The validation run used a Rojo-generated local `.rbxlx`, not the live experience. Nothing was published, and the connected Junkyard Empire experience was not overwritten.

## Security assertions exercised

- Non-owners cannot begin or read inspection.
- Actions before begin, unknown actions, and unmet prerequisites fail closed.
- Identical registration/begin/action retries do not duplicate progress.
- A deterministic vehicle identity cannot be rebound to a different recovery audit.
- Initial, walkaround, component, serial, and complete views expose only their earned facts.
- Quick-sell cost/value, recovery cost, RNG seed, guarantee state, exact hidden condition, originality, matching numbers, and OriginalFloat remain absent until their approved stages.
- Exact float precision survives metric evaluation; outputs and projections are recursively frozen.
- Config cycles, unreachable/duplicate facts, unknown references, injected facts, and revision mismatches fail validation.

## Scope locks

- No active inspection runtime.
- No client code or UI.
- No RemoteEvent or RemoteFunction.
- No real persistence or DataStore usage.
- No live economy, sale, repair, restoration, commerce, analytics dispatch, multiplayer economy, map, or asset import.
- No live Roblox publish.
- PR #5 remains draft and unmerged for the owner's personal crane-loop playtest.

## Known limitations

- Memory progress disappears at server shutdown and is not a production save claim.
- Range-position rarity is not a population/world-record rank and cannot drive final value yet.
- Inspection duration, tools, proximity, rate limiting, UI, audio, VFX, and subjective discovery pacing still require later runtime work and owner playtesting.
- Append-only provenance events and atomic vehicle/part custody remain separate future engineering slices.

## Next logical safe step

Implement a bounded append-only provenance event contract/ledger or harden atomic vehicle/part custody and operation locks. Keep either change server-only and separately reviewable until the owner returns.
