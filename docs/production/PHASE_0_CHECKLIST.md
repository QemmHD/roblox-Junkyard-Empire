# Phase 0 - Foundation and Project Control

Phase 0 is the exact earliest development phase. Its purpose is to ensure the project can be safely built, reviewed, recovered, measured, and owned before player-facing feature work begins.

## Ownership and accounts - owner action required

- [ ] Confirm the Roblox community/group that will own the experience and assets.
- [ ] Verify owner email, two-factor authentication, recovery methods, and backup ownership plan.
- [ ] Define least-privilege roles for builds, assets, data, analytics, revenue, publishing, and moderation.
- [ ] Confirm Git hosting ownership and remote backup.
- [ ] Record ownership of external tools, domains, handles, and source assets.

## Environments - owner action required

- [x] Verify the current published place as development only (`GameId 10751983634`, `PlaceId 80302317643422`).
- [ ] Recreate/confirm the development experience under the approved community/group; current creator type is User.
- [ ] Create and visibly label separate staging and production experiences/places.
- [ ] Separate persistent data namespaces and environment identifiers.
- [ ] Verify production blocks Studio API/debug grants.
- [ ] Define test-only commerce mocks; do not use live purchases for tests.

## Repository and documentation

- [x] Initialize a recoverable repository structure.
- [x] Add product lock, architecture map, security rules, risk register, and phase gates.
- [x] Add asset/license ledger and release-manifest template.
- [ ] Configure a remote and protected production branch.
- [x] Document filesystem authority, script mapping, and safe Studio synchronization workflow.
- [ ] Configure the owner-approved persistent Studio script-sync tooling.
- [x] Create the first reviewed baseline commit.
- [x] Run a repository secret-pattern scan; no credential-like values found.

## Product lock

- [x] Record pitch, audience, fantasy, pillars, anti-scope, first playable, mobile baseline, fictional-brand rule, and monetization promise.
- [ ] Owner approves the product lock and visual reference direction.

## Technical contracts

- [x] Establish runtime service layout and server-authority rules.
- [x] Add build/content/schema versions and conservative feature locks.
- [x] Add structured results and explicit vehicle-state transitions.
- [x] Mirror the initial contract modules into the development place and pass server-start checks.
- [x] Implement versioned PlayerProfile, VehicleRecord, PartRecord, and transaction contracts with validators.
- [x] Define stable ID conventions, remote intent schemas, rate limits, replay protection, and schema-version behavior.
- [x] Add a memory-only persistence adapter behind a disabled feature flag.
- [ ] Owner approves the canonical schemas, service boundaries, and remote-security contract.

## Analytics plan

- [x] Define first-playable funnel and required event families.
- [x] Create the foundation analytics event contract, dispatcher interface, naming/version validation, and test sink.
- [ ] Approve the complete first-loop event dictionary before Phase 1.

## Phase 0 exit gate

Phase 1 does not start until ownership/recovery, environment separation, remote backup, product lock, architecture/schema approval, asset ledger, first-loop analytics, and secret scanning are all verified.
