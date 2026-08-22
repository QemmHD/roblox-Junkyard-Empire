# Custody State Hydration Foundation Report

Date: August 22, 2026

Build: `0.4.5-custody-state-hydration`

Branch: `codex/custody-state-hydration`

Base / rollback target: `5541b3ba91eade6789a11de61e0abe79f1f37d98` (`codex/custody-journal-recovery`, draft PR #10)

Implementation commit: `6395441b4eb3676c5c975d3f03ea60ecd3e242c5`

Status: **TECHNICAL PASS - DRAFT/UNMERGED**

## Objective

Prove that authoritative custody state and its transaction record can be hydrated into fresh server-domain services and reconciled after the two important crash windows: journal/ledger commit with a Failed transaction, and journal commit with only a Pending transaction record. This remains a bounded server/security slice with no real persistence or player-facing behavior.

## Completed work

- Schema-v1 closed custody recovery outcome and independent validator.
- Read-only validated journal preview before mutation.
- Exact ledger/journal/recovery-service binding checks that reject split wiring.
- Closed transaction request and record validation.
- Generic transaction-record hydration with exact outcome replay/conflict rules.
- Read-only reconciliation preflight against the exact reconstructed custody transaction fingerprint.
- Evidence-gated Pending/Failed to Committed reconciliation.
- Dedicated `RECOVERY_REQUIRED` result for a post-settlement completion-clock failure.
- Reversible transaction record-sink writes and protected start/completion clocks.
- Memory persistence progression guards, immutable transaction identity, monotonic reconciliation time, and balance-projection preservation.
- Exact retry after reconciliation returns the recovered write set without rerunning the custody handler.

## Automated and Studio validation

- Foundation baseline: 14/14.
- Phase 0 / technical contracts: 90/90.
- Preserved Phase 1 core-domain: 64/64.
- Preserved Master Foundation: 313/313.
- Preserved Phase 2 wreck pools: 142/142.
- Preserved collector discovery: 79/79.
- Preserved provenance ledger: 86/86.
- Preserved atomic custody: 154/154.
- Preserved custody journal/recovery: 82/82.
- New custody state hydration/reconciliation checks: 97/97.
- Total real local-file Studio server checks: **1,121/1,121**.
- Phase 2 simulations: all three 100,000-recovery gates passed unchanged.
- Creator Output: expected simulation, direct-test, and runtime-ready lines; zero project warnings/errors.
- Rojo build: passed.
- Rojo sourcemap: passed.
- Generated place SHA-256: `DFA39433EF729161D12B84D3570EB93A5D312B671134CFE93CD3EFD034A0703B`.
- Filesystem/sourcemap/generated-place source mapping: 115/115/115 Luau scripts.
- Generated and Studio RemoteEvents/RemoteFunctions: 0/0.
- Saved Workspace source nodes: 0; local generated Workspace contained only Camera and Terrain.
- Git whitespace, DataStore, commerce, remote construction, unsafe loader, numeric require, outbound-request, production secret-assignment, and TODO/FIXME/HACK scans: clean.

Validation used a Rojo-generated local `.rbxlx`. Nothing was published, and the connected Junkyard Empire experience was not overwritten.

## Fault and security assertions exercised

- Pending, Failed, Committed, Rejected, changed-record, changed-outcome, and changed-fingerprint hydration/reconciliation paths.
- Journal acknowledgement outage after complete ledger commit, followed by fresh ledger and Failed transaction hydration.
- Final transaction-record sink outage after journal acknowledgement, followed by fresh ledger and Pending transaction hydration.
- Exact transfer and reconciliation replay after recovery with no duplicate lineage.
- Mismatched transaction fingerprint rejects before journal application.
- Unrelated journal, ledger, or recovery-service construction fails immediately.
- Start-clock failure creates no record; completion-clock failure creates a recoverable auditable record.
- Record sink throw/false/failed Result restores the prior in-memory record.
- Persistent terminal-state regression, request-fingerprint replacement, backward completion time, and introduced balance data are rejected.
- Recovery preserves every generated part's permanent `originalFloat`.

## Scope locks and limitations

- All adapters are server-lifetime memory only; there is no DataStore or cross-server/session durability claim.
- Baseline lineage is supplied as a validated RecoveryResult in tests; no production record enumeration/load orchestration exists.
- Transaction outcome/evidence snapshots are not durably stored by a production adapter.
- No automatic startup recovery scheduler, retry backoff, alerting, quarantine queue, journal compaction, or backup strategy.
- No cross-profile atomic owner partition move, currency settlement, inventory mutation, sale, scrap, trade, auction, endpoint, UI, analytics dispatch, or live publish.
- Draft PRs #5 and #7 remain separately blocked on the owner's personal crane/interface playtest.

## Next logical safe step

Add a memory-only authoritative custody snapshot repository that validates and loads a complete vehicle, installed parts, lineage, journal entry, and transaction record as one bounded hydration input. Keep DataStore, player economy, and runtime endpoints disabled until that contract is proven.
