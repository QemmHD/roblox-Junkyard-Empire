# Phase 2 Wreck Pools and Recovery Probability Report

## Current Objective

Build only the authoritative server/domain foundation that decides and permanently commits a future crane recovery. Terminal UI, reveal presentation, crane delivery, map, restoration, selling, real persistence, commerce, remotes, and multiplayer remain out of scope and disabled.

## Implementation

- Three server-only recovery source prototypes: Municipal Tow Load, Insurance Recovery, and Collector Recovery.
- Typed schema-v1 pool, float-distribution, rarity, salvage-guarantee, and recovery-result contracts.
- Strict pool/distribution/result validation and content cross-reference validation.
- Stable weighted selection, isolated RNG namespaces, compatible part blueprints, multidimensional planning valuation, immutable materialization, transaction replay protection, and gated simulation tooling.
- `BuildConfig`: Phase 2, build `0.4.0-phase-2-wreck-pools`, content version 4, schema version 2.
- Only `WreckProbabilityInfrastructure` was enabled. All gameplay/platform flags remain false.

## Wreck Pool Architecture

Pools use immutable pool/definition IDs and explicit versioning. Configuration includes earned-currency cost/access, family and trim weights, condition/part curves, originality/history tendencies, missing/severe-damage/rare-component probabilities, reward constraints, guarantee hooks, quick-sell planning, jackpot threshold, and statistical tolerance ranges.

The initial production content registry intentionally remains one Ironclad Mule family with Common, Uncommon, and Rare configuration tiers. Multi-entry weighted selection is exercised by deterministic synthetic fixtures; later approved vehicle definitions can enter pool weights without changing the engine.

## Float Architecture

Continuous float runs from 0 (preserved) to 1 (deteriorated). Supported deterministic curves are Uniform, WeightedBuckets, Bimodal, and TruncatedNormalLike. Part floats are mapped into each PartDefinition's minimum/maximum and become permanent PartRecord identity. Mechanical health is a separate result influenced by float, quality tendency, and severe damage.

## Part Generation

Every physical slot independently decides presence, compatible definition, originality, matching identity, float, mechanical health, and rare factory-variant status through named substreams. All materialized parts validate against vehicle/slot compatibility. Matching parts retain the original vehicle UUID and serial. Different recovery seeds create different VehicleRecord and PartRecord identities even when the family repeats.

## Rarity / Condition Independence

Vehicle/configuration rarity is derived only from family and trim. It is not promoted by condition, history, or a rare component. Tests explicitly prove Rare + terrible condition, Common + exceptional condition, Common + rare component, and Rare + missing engine outcomes. Observed rarity/float Pearson correlation stayed near zero in all three 100,000-roll simulations:

- Municipal: -0.00137
- Insurance: -0.00046
- Collector: +0.00511

## Recovery Result Contract

Schema-v1 RecoveryResult links audit/transaction ID, player, pool ID/version, server seed, selected definition/configuration, owned InTransit VehicleRecord, installed PartRecords, permanent float/mechanical/originality/history facts, separated rarity metadata, preliminary value, guarantee state before/after, and server timestamp. The full object is recursively frozen. Exact transaction replay returns the committed result without a new seed or charge; reused operation IDs and duplicate vehicle identity fail before settlement.

## Guarantee Foundation

Salvage Guarantee state is explicit and pool-specific. Counters track recoveries since configured Rare+ vehicle/configuration and since a planning-value threshold. A rare guarantee filters eligible family/trim entries and records `rare_threshold`; it does not alter condition, history, or component rolls. High-value attempt hooks validate and activate in tests but remain disabled in starter balance.

Observed guarantee activation frequency:

- Municipal: 3.0800%
- Insurance: 2.2890%
- Collector: 0.8180%

## Distribution Simulation Results

Each pool ran 100,000 recoveries through the same probability blueprint path used by materialization.

| Pool | Mean float | Complete parts | Original parts | Rare configuration | Special history | Jackpot |
|---|---:|---:|---:|---:|---:|---:|
| Municipal Tow Load | 0.5991 | 73.64% | 36.01% | 5.08% | 21.88% | 1.256% |
| Insurance Recovery | 0.4801 | 87.46% | 51.94% | 9.93% | 27.95% | 0.707% |
| Collector Recovery | 0.3438 | 92.24% | 73.98% | 25.47% | 52.05% | 0.811% |

All configured tolerance gates passed. Family distribution is currently 100% Ironclad Mule by the explicit no-final-vehicle-content boundary; trim, condition, parts, originality, damage, and history provide present variation.

## Economy Simulation Results

These are development planning values, not a live economy.

| Pool | Cost | Mean | P10 | Median | P90 | P99 | Value > cost | Value < cost | Mean quick-sell | Quick-sell > cost |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Municipal Tow Load | 1,150 | 1,469.97 | 889 | 1,467 | 2,050 | 2,548 | 75.23% | 24.70% | 1,175.98 | 52.49% |
| Insurance Recovery | 1,850 | 2,098.99 | 1,460 | 2,118 | 2,693 | 3,222 | 69.98% | 29.94% | 1,007.51 | 0.04% |
| Collector Recovery | 3,000 | 2,936.75 | 2,021 | 2,920 | 3,862 | 4,907 | 45.66% | 54.29% | 1,527.11 | 0.13% |

Municipal provides the intended progression floor: quick-sell has both wins and losses with a slightly positive mean. Insurance and Collector are deliberately poor immediate-liquidation choices, preserving their future repair/history/collector-risk personalities. Final balance still depends on later restoration, parts, disposition, and progression systems.

## Exact Test Counts

- Foundation baseline: 14
- Phase 0 / technical contracts: 90
- Preserved Phase 1 core-domain: 64
- Preserved Master Foundation: 313
- Phase 2 wreck-pool/probability/economy: 142
- Total real Studio server checks: **623/623 passed**
- Large simulations inside the gate: **300,000** recovery blueprints, plus a separate 100,000-selection weighted-distribution fixture.

## Studio Validation

- Open experience: CreatorType Group; CreatorId `1072194538`; Game ID `10751983634`; Place ID `80302317643422`.
- Full Play server Output: three expected simulation lines and one expected runtime-ready line.
- Unexpected warnings: 0. Unexpected errors: 0.
- Runtime RemoteEvents/RemoteFunctions: 0.
- `Workspace.CoreLoopPrototype`, `Workspace.AcquisitionTestYard`, and `Workspace.CraneTerminal`: absent during Play and absent after stop.
- Filesystem/Studio parity: 85 scripts vs. 85 scripts; zero missing, extra, or normalized source differences.
- Studio returned to Edit mode.

## Source Control

- PR #3 merged to `main` as `45a30a57464e515b6a63a5b1015627024aa9c3e8`.
- Controlled branch: `codex/phase-2-wreck-pools`.
- Validated implementation commit: `eb688f39228611000456fe5700b585f583b2ac9c`.
- Rojo build and sourcemap: passed.
- Generated place SHA-256: `B32A18FB287D1D0B08AE534EE64878ADB1426E692F029C276D67BD3F449D4509`.
- Deferred-platform scan: no nondeterministic RNG, DataStore, commerce, remote construction, MessagingService, MemoryStore, or HTTP-post references.
- Secret-pattern scan: clear.

## Known Risks

- Only one approved production vehicle family exists. The engine supports multiple families, but actual rare-family mix cannot be play-balanced until additional data-only definitions are separately approved.
- Preliminary value is intentionally not a final sale valuation. Restoration cost, parts disposition, market demand, storage pressure, and progression income are absent.
- The memory recovery facade proves authority and replay behavior but is not durable across server shutdown. Real persistence, locks, transaction recovery, and migrations remain deferred.
- Float bands and all costs/weights are planning values. They require later player behavior and economy telemetry before production sign-off.

## Phase 2 Gate Status

**PASS — bounded server/domain probability foundation closed.** All listed critical gates passed with no unexpected Studio warning/error, no source drift, no platform-scope leakage, and no uncommitted implementation change.

## Next Step

Begin a separately controlled player-facing acquisition slice: server commits the RecoveryResult first, then terminal selection/reveal and physical crane delivery present that already-determined result. Do not add garage, restoration, live selling, real persistence, commerce, or multiplayer in that slice.
