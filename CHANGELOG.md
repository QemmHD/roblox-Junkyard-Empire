# Changelog

## Unreleased

- Connected authoritative RecoveryResult generation to the existing unique collectible, progressive inspection, and provenance domains through a fail-closed server-only integration gate.
- Added recovery/vehicle/part operation locks, immutable registration receipts, exact integration replay, changed-fact and duplicate-identity rejection, and inspection rollback on provenance failure.
- Added 129 integration checks covering client fact injection, identity/ownership/lineage, progressive redaction, float and matching-number immutability, malformed/non-finite input, replay, rollback, and re-entrant lock conflicts; the full local Studio gate now passes 916/916.
- Added schema-v1 append-only provenance events and a server-only memory ledger with bounded chains, owner continuity, server-owned event identity/timestamps, exact replay protection, immutable history views, and fail-before-commit sink behavior.
- Upgraded generated RecoveryResult snapshots to schema v2 so every vehicle and part history reference resolves to a deterministic validated genesis event; added 85 provenance checks while preserving all 702 prior checks (787/787 in real local-file Studio).
- Added custody guardrails that reject partial transfer of installed parts or vehicles still carrying installed-part references; whole-vehicle bundle settlement remains deliberately deferred.
- Added a server-only collector-discovery foundation on isolated branch `codex/collector-discovery-foundation` while the crane recovery PR remains draft and owner-playtest blocked.
- Added a validated nine-fact/seven-action inspection graph, owner-authorized idempotent memory progress, exact definition-relative float metrics, and recursively frozen projections that omit all unrevealed and settlement-sensitive facts.
- Added 79 collector-discovery checks while preserving the complete 623-check Phase 2 gate; a real local-file Studio server run passes 702/702 with zero project Output warnings/errors and no remotes.
- Merged approved PR #3 / Master Phase 1 into `main`, then created controlled branch `codex/phase-2-wreck-pools` from merge commit `45a30a5`.
- Added three server-only recovery source prototypes: Municipal Tow Load, Insurance Recovery, and Collector Recovery, with immutable versioned IDs and distinct cost, trim, condition, completeness, originality, rare-component, damage, history, guarantee, and planning configurations.
- Added stable weighted selection, uniform/weighted-bucket/bimodal/truncated-normal-like float generation, compatible deterministic part generation, preliminary multidimensional valuation, and explicitly isolated RNG namespaces.
- Added canonical deep-frozen RecoveryResult records, development-memory recovery transactions, server-resolved seeds/cost/access, exact replay behavior, duplicate-item prevention, and explicit pool-specific salvage-guarantee counters.
- Added 100,000-recovery-per-pool probability/economy simulations with enforced tolerance gates and comprehensive Phase 2 server tests while retaining all 481 earlier checks.
- Started the owner-approved Master Implementation Order on isolated branch `codex/phase-1-master-foundation`; all gameplay/platform feature flags are disabled for this foundation build.
- Added schema-v1 vehicle/part definitions, one Ironclad Mule family, six part definitions, nine physical slots, and strict cross-reference/content validation.
- Evolved VehicleRecord and PartRecord to schema v2 with sequential v1 migrations, permanent collector identity, provenance/market summaries, and bounded histories.
- Added namespaced deterministic RNG streams, server GUID/deterministic instance IDs, vehicle/part instance services, expanded session-owned persistence interfaces, and idempotent transaction records.
- Added 313 master-foundation checks while retaining all prior baseline, Phase 0, and core-domain regression coverage.
- Closed Phase 0 after verifying group CreatorId `1072194538` with unchanged Game and Place IDs.
- Added the bounded Phase 1 Ironclad Mule loop: deterministic generation, discovery, inspection, acquisition decision, replay-safe purchase, and memory-backed ownership/state.
- Added a runtime-only primitive wreck with a sequential ProximityPrompt; no map or later gameplay systems were added.
- Added 1,000-fixture generator validation and end-to-end acquisition regression coverage.
- Created the private GitHub remote and established `main` plus the Phase 0 feature branch from the existing history.
- Recorded owner approval of the Product Lock and Phase 0 technical contracts.
- Added a pinned, non-destructive Rojo source mapping with deterministic build/sourcemap verification and a live Studio sentinel.
- Completed the bounded v1 analytics dictionary for the first acquisition loop while leaving external dispatch disabled.
- Added canonical PlayerProfile, VehicleRecord, and PartRecord contracts with defaults and validation.
- Added stable definition/instance ID conventions and validators.
- Added replay-safe server transaction, remote-intent security, analytics dispatch, and structured logging contracts.
- Added a disabled memory-only persistence adapter and expanded deterministic contract coverage.
- Documented development/staging/production and filesystem-to-Studio synchronization strategies.
- Started Phase 0 foundation and project-control documentation.
- Added versioned development build configuration and conservative feature locks.
- Added explicit vehicle state-transition contracts and structured result helpers.
- Added foundation validation and server-start smoke tests.
