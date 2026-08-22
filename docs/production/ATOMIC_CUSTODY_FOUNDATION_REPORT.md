# Atomic Custody Foundation Report

Date: August 22, 2026

Build: `0.4.3-atomic-custody-foundation`

Branch: `codex/atomic-custody-foundation`

Base: `a82fd3df15b39a21978e4736c15d015e3bd8682c` (`codex/provenance-ledger-foundation`, draft PR #8)

Implementation commits: `773c62ce67261336ce4b6d510a839e83a5042013`, `59bbd5ceb639b86447c45ecdaba76e0b649a813d`

Status: **TECHNICAL PASS - DRAFT/UNMERGED**

## Objective

Ensure a future vehicle sale or transfer cannot change vehicle custody while leaving installed parts behind. This is a bounded server-only ownership/security slice. It does not add a sale, economy reward, remote, UI, persistence, trade, auction, or production behavior.

## Completed work

- Versioned configurable transferable vehicle-state allowlist.
- Closed server transfer request and existing `TransactionBoundary` integration.
- Transaction fingerprint containing the exact server-resolved installed-part set.
- Exact vehicle/slot/part completeness checks and duplicate/unrelated part rejection.
- Batch staging for all ownership events and projected records before any ledger mutation.
- Schema-v1 closed custody write set plus independent cross-record/event validator.
- Optional one-call atomic batch sink with one frozen validated pre-commit write set.
- Exact replay, changed-owner/changed-bundle conflict, and current-owner authorization.
- Global event-ID reservation across each bundle.
- Operation lock conflict checks and matching-lock release on successful settlement.
- Registered immutable identity fingerprints that reject OriginalFloat, wear, matching-number, origin, or definition substitution.
- State guards and owner-count updates for the vehicle and every installed part.

## Automated and Studio validation

- Foundation baseline: 14/14.
- Phase 0 / technical contracts: 90/90.
- Preserved Phase 1 core-domain: 64/64.
- Preserved Master Foundation: 313/313.
- Preserved Phase 2 wreck pools: 142/142.
- Preserved collector discovery: 79/79.
- Provenance ledger checks: 86/86.
- New atomic custody checks: 154/154.
- Total real local-file Studio server checks: **942/942**.
- Phase 2 simulations: all three 100,000-recovery gates passed unchanged.
- Creator Output: expected simulation and runtime-ready lines; zero project warnings/errors.
- Rojo build: passed.
- Rojo sourcemap: passed.
- Generated place SHA-256: `84AE47E134659B24B0EFAF3AB6E9F6B24FCA3FF29B946BE43788D2ECFAD8E309`.
- Filesystem/generated-place source mapping: 106/106 Luau scripts.
- Generated RemoteEvents/RemoteFunctions: 0/0.
- Saved Workspace source nodes: 0.
- Git whitespace, DataStore, commerce, remote construction, unsafe loader, numeric require, outbound-post, secret, and TODO/bypass scans: clean.

The validation used a Rojo-generated local `.rbxlx`. Nothing was published, and the connected Junkyard Empire experience was not overwritten.

## Security assertions exercised

- Missing, duplicate, unrelated, or wrong-vehicle parts reject the whole transfer.
- A modified permanent part float is rejected against registered immutable identity.
- Terminal/active-work vehicle states and another operation's lock reject settlement.
- The current owner must authorize the transaction; unauthorized attempts are recorded Rejected.
- Every vehicle/part ownership event shares the operation and advances exactly one chain sequence.
- Exact replay does not duplicate events or owner counts.
- Changed target owner or changed part membership reusing an operation conflicts.
- Event-ID collision, history capacity, batch sink failure, and legacy non-atomic sink all leave every history unchanged.
- The accepted batch sink sees one frozen pre-commit write set.
- Unknown economic fields, detached history references, inconsistent destination owners, and missing projections invalidate the write set itself.
- Successful settlement releases matching locks and preserves OriginalFloat, wear identity, matching numbers, and installation links.

## Scope locks and limitations

- Memory-only; no DataStore or cross-server/session settlement.
- No account/profile destination validation beyond a positive server-resolved user ID.
- No currency, price, tax, fee, sale, scrap, listing, trade, auction, escrow, or inventory movement.
- No endpoint, UI, analytics dispatch, player-facing runtime, or live publish.
- Durable atomic persistence of transaction record, events, vehicle, and parts remains required before enabling economy settlement.
- Draft PRs #5 and #7 remain separately blocked on the owner's personal crane/interface playtest.

## Next logical safe step

Add memory-adapter hydration and crash-recovery contracts for provenance/custody, including an atomic write-set interface, without turning on real DataStore persistence. Alternatively, continue independent definition/content validation work while persistence design remains reviewable.
