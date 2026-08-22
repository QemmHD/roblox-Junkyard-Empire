# Remote Security Contract

No production RemoteEvents or RemoteFunctions are created in Phase 0. The reusable contract is established and tested first.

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

The initial `request_purchase_vehicle` schema intentionally accepts only `operationId` and `vehicleId`; a client-provided `pricePaid` field fails validation.

