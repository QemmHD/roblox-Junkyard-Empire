# Phase 0 - Foundation and Project Control

Phase 0 is the exact earliest development phase. Its purpose is to ensure the project can be safely built, reviewed, recovered, measured, and owned before player-facing feature work begins.

## Ownership and accounts - owner action required

- [ ] Confirm the Roblox community/group that will own the experience and assets.
- [ ] Verify owner email, two-factor authentication, recovery methods, and backup ownership plan.
- [ ] Define least-privilege roles for builds, assets, data, analytics, revenue, publishing, and moderation.
- [ ] Confirm Git hosting ownership and remote backup.
- [ ] Record ownership of external tools, domains, handles, and source assets.

## Environments - owner action required

- [ ] Create and visibly label development, staging, and production experiences/places.
- [ ] Separate persistent data namespaces and environment identifiers.
- [ ] Verify production blocks Studio API/debug grants.
- [ ] Define test-only commerce mocks; do not use live purchases for tests.

## Repository and documentation

- [x] Initialize a recoverable repository structure.
- [x] Add product lock, architecture map, security rules, risk register, and phase gates.
- [x] Add asset/license ledger and release-manifest template.
- [ ] Configure a remote and protected production branch.
- [ ] Configure the agreed Studio script-sync workflow.
- [ ] Create the first reviewed baseline commit.

## Product lock

- [x] Record pitch, audience, fantasy, pillars, anti-scope, first playable, mobile baseline, fictional-brand rule, and monetization promise.
- [ ] Owner approves the product lock and visual reference direction.

## Technical contracts

- [x] Establish runtime service layout and server-authority rules.
- [x] Add build/content/schema versions and conservative feature locks.
- [x] Add structured results and explicit vehicle-state transitions.
- [x] Mirror the initial contract modules into the development place and pass server-start checks.
- [ ] Approve full PlayerProfile, VehicleRecord, PartRecord, and TransactionRecord schemas.
- [ ] Define remote schemas, rate limits, operation locks, and old-profile fixtures.

## Analytics plan

- [x] Define first-playable funnel and required event families.
- [ ] Create event dictionary modules and naming validation.
- [ ] Verify development event output before gameplay work.

## Phase 0 exit gate

Phase 1 does not start until ownership/recovery, environment separation, remote backup, product lock, architecture/schema approval, asset ledger, first-loop analytics, and secret scanning are all verified.
