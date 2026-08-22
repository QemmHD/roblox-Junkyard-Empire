# Phase 0 - Foundation and Project Control

Phase 0 is the exact earliest development phase. Its purpose is to ensure the project can be safely built, reviewed, recovered, measured, and owned before player-facing feature work begins.

## Ownership and accounts - owner action required

- [x] Approve a dedicated owner-controlled Roblox community/group as the target owner.
- [ ] Verify the exact community/group and completed experience transfer; current Studio metadata still reports User ownership.
- [ ] Verify owner email, two-factor authentication, recovery methods, and backup ownership plan.
- [ ] Define least-privilege roles for builds, assets, data, analytics, revenue, publishing, and moderation.
- [x] Confirm Git hosting ownership and private remote backup (`QemmHD/junkyard-empire`).
- [ ] Record ownership of external tools, domains, handles, and source assets.

## Environments - owner action required

- [x] Verify the current published place as development only (`GameId 10751983634`, `PlaceId 80302317643422`).
- [ ] Recreate/confirm the development experience under the approved community/group; current creator type is User.
- [x] Reserve separate staging and production architecture; defer creating unused experiences until persistence/commerce/release-candidate work requires them.
- [x] Define separate development, staging, and production data namespaces and environment identifiers.
- [ ] Verify production blocks Studio API/debug grants.
- [ ] Define test-only commerce mocks; do not use live purchases for tests.

## Repository and documentation

- [x] Initialize a recoverable repository structure.
- [x] Add product lock, architecture map, security rules, risk register, and phase gates.
- [x] Add asset/license ledger and release-manifest template.
- [x] Configure private `origin` and stable `main`; document the current-plan branch-protection limitation and operational no-direct-push policy.
- [x] Document filesystem authority, script mapping, and safe Studio synchronization workflow.
- [x] Configure pinned Rojo mapping/build verification and a live Studio source-sync sentinel.
- [x] Create the first reviewed baseline commit.
- [x] Run a repository secret-pattern scan; no credential-like values found.

## Product lock

- [x] Record pitch, audience, fantasy, pillars, anti-scope, first playable, mobile baseline, fictional-brand rule, and monetization promise.
- [x] Owner approves the Product Lock as the Phase 0 baseline.

## Technical contracts

- [x] Establish runtime service layout and server-authority rules.
- [x] Add build/content/schema versions and conservative feature locks.
- [x] Add structured results and explicit vehicle-state transitions.
- [x] Mirror the initial contract modules into the development place and pass server-start checks.
- [x] Implement versioned PlayerProfile, VehicleRecord, PartRecord, and transaction contracts with validators.
- [x] Define stable ID conventions, remote intent schemas, rate limits, replay protection, and schema-version behavior.
- [x] Add a memory-only persistence adapter behind a disabled feature flag.
- [x] Owner approves the canonical schemas, service boundaries, and remote-security contract.

## Analytics plan

- [x] Define first-playable funnel and required event families.
- [x] Create the foundation analytics event contract, dispatcher interface, naming/version validation, and test sink.
- [x] Approve and validate the bounded first-loop event dictionary before Phase 1.

## Phase 0 exit gate

The code and repository gates are complete. Phase 1 remains blocked until the owner verifies account recovery/security and the exact Roblox community/group ownership transfer. Physical staging/production creation is intentionally deferred until real persistence, commerce, migration, or release-candidate testing makes it valuable.
