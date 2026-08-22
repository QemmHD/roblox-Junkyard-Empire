# Remote Security Contract

No RemoteEvents or RemoteFunctions are created in Master Phase 1. The reusable Phase 0 contract and legacy acquisition-intent fixtures remain regression-tested, but `RemoteEndpoints` and all gameplay flags are false.

The `0.4.1-collector-discovery-foundation` branch also creates no remote. `InspectionService` accepts only server-resolved actor context, an authoritative registered vehicle ID, and a semantic action definition ID. Its `DiscoveryProjectionService` establishes the redaction boundary a later endpoint may return, but endpoint construction, proximity, rate limiting, and live UI wiring remain disabled.

The `0.4.2-provenance-ledger-foundation` branch also creates no remote. Its ledger accepts only server-internal semantic append inputs; callers cannot submit event IDs, entity IDs, prior owner, timestamps, sequence, previous-event links, or arbitrary metadata. Any future endpoint must resolve actor and authoritative record before invoking this service through a transaction boundary.

The `0.4.3-atomic-custody-foundation` branch also creates no remote. `CustodyTransferService` accepts only operation, server actor, vehicle, expected owner, and destination owner intent; the authoritative server caller supplies the record bundle, and its exact part IDs enter the transaction fingerprint. Prices, balances, item identity, float, event data, and settlement results are never client fields.

The `0.4.4-custody-journal-recovery` branch also creates no remote. Journal staging, acknowledgement, and recovery are server-internal. Recovery accepts only a validated operation ID, loads the authoritative journal entry, authenticates its complete write set, and preflights every entity before applying anything. A client cannot submit or acknowledge a journal payload.

The `0.4.5-custody-state-hydration` branch also creates no remote. Transaction hydration, journal preview, fingerprint preflight, recovery evidence, and status reconciliation are server-startup/domain operations. A client cannot supply a transaction record/outcome, recovery write set, reconciliation policy, owner transition, or part membership.

The `0.4.6-custody-snapshot-repository` branch also creates no remote. Snapshot save/load, baseline lineage hydration, journal hydration, transaction hydration, and recovery coordination are server-only persistence-boundary operations. A client cannot supply a snapshot, baseline record, event, transaction record, recovered owner, float, part set, or capture timestamp.

The `0.4.7-custody-startup-recovery` branch also creates no remote. Snapshot enumeration, run IDs, retry classification, attempt counts, quarantine decisions, recovery reports, and planner clocks are server-owned. A client cannot trigger a planner run, select or reorder operations, reset attempts/quarantine, or submit recovery diagnostics.

## Intent model

Clients request intent; servers decide outcomes.

- Good: `request_purchase_vehicle(operationId, vehicleId)`
- Rejected: client-supplied price, reward, balance, rarity, condition result, or ownership.

Every future endpoint must:

1. resolve the server-owned player context;
2. validate the named intent and reject unknown fields;
3. validate types, lengths, enums, IDs, and finite numeric ranges;
4. consume a player/action rate-limit token;
5. authorize ownership and permissions;
6. validate state and proximity/context where relevant;
7. execute through a replay-safe transaction boundary for important mutations;
8. return a structured client-safe result;
9. log rejection codes without exposing internals.

The legacy `request_purchase_vehicle` fixture intentionally accepts only `operationId` and `vehicleId`; a client-provided `pricePaid` field fails validation. It is not an active endpoint in this build. Phase 2 terminal/crane intents require separately approved schemas and context checks.

