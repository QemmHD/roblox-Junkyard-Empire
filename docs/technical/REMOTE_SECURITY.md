# Remote Security Contract

Phase 3 creates exactly two runtime-only endpoints because the player-facing UI genuinely requires a client/server boundary:

- `ReplicatedStorage.JunkyardEmpireRemotes.RecoveryIntent` - RemoteFunction for exact named intent requests and client-safe results.
- `ReplicatedStorage.JunkyardEmpireRemotes.RecoveryState` - RemoteEvent for server-to-client presentation/state notifications only.

The folder and both endpoints are created on Play and are absent again in Edit mode. No other RemoteEvent or RemoteFunction is created by project code.

## Phase 3 exact intents

- `request_experience_state {}`
- `view_recovery_source { poolId }`
- `request_crane_recovery { operationId, poolId, reducedMotion }`
- `request_reveal_skip { recoveryOperationId }`
- `request_store_vehicle { operationId, recoveryOperationId }`
- `request_quick_sell_vehicle { operationId, recoveryOperationId }`
- `request_property_upgrade { operationId, upgradeId }`

Unknown and extra fields fail. Clients cannot submit cost, balance, seed, probability, result, rarity, condition, history, value, sale amount, capacity, ownership, or state. Recovery and property-upgrade intents also require server-measured proximity; recovery requires an available active lot/intake. Store, Quick Sell, upgrade, and recovery settlement run through replay-safe transaction boundaries and server-owned session state. Per-intent token buckets reject spam.

The `0.4.1-collector-discovery-foundation` branch also creates no remote. `InspectionService` accepts only server-resolved actor context, an authoritative registered vehicle ID, and a semantic action definition ID. Its `DiscoveryProjectionService` establishes the redaction boundary a later endpoint may return, but endpoint construction, proximity, rate limiting, and live UI wiring remain disabled.

The `0.4.2-provenance-ledger-foundation` branch also creates no remote. Its ledger accepts only server-internal semantic append inputs; callers cannot submit event IDs, entity IDs, prior owner, timestamps, sequence, previous-event links, or arbitrary metadata. Any future endpoint must resolve actor and authoritative record before invoking this service through a transaction boundary.

The `0.4.3-atomic-custody-foundation` branch also creates no remote. `CustodyTransferService` accepts only operation, server actor, vehicle, expected owner, and destination owner intent; the authoritative server caller supplies the record bundle, and its exact part IDs enter the transaction fingerprint. Prices, balances, item identity, float, event data, and settlement results are never client fields.

The `0.5.1-recovery-discovery-integration` branch also creates no remote. `RecoveryService` still accepts only operation ID, server-resolved player ID, and pool ID; float, matching numbers, owner, price, value, seed, provenance, or outcome fields are rejected. `RecoveryDiscoveryIntegrationService` accepts only the complete server-generated RecoveryResult and exposes player reads through the redacted inspection projection. Its server registration receipt contains hidden part relationships and must never be returned by a future client endpoint.

The `0.4.4-part-removal-foundation` branch also creates no remote. `PartRemovalService` accepts only server-resolved operation, actor, vehicle, exact part, and source slot intent; destination, record bodies, float, matching numbers, ownership, price, value, provenance, and result state are not client fields. Only its closed receipt is suitable for a future client response.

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

The legacy `request_purchase_vehicle` fixture intentionally accepts only `operationId` and `vehicleId`; a client-provided `pricePaid` field fails validation. It is not an active endpoint in this build.

