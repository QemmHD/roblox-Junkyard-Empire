# Changelog

## Unreleased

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
