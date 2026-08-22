# Provenance Ledger Foundation

Status: **Validated server/domain infrastructure on an isolated draft branch. No endpoint or persistent store is enabled.**

## Explorer structure

```text
ReplicatedStorage
  Shared
    Config
      ProvenanceConfig
    Types
      ProvenanceTypes
    Validation
      ProvenanceEventValidator

ServerScriptService
  Server
    Services
      ProvenanceEventFactory
      ProvenanceLedgerService
    Tests
      ProvenanceLedgerFoundationTest
```

## Event contract

`ProvenanceEvent` schema v1 is an immutable historical fact with:

- a `history_...` event UUID;
- a fixed event definition (`provenance_created`, `provenance_discovered`, or `provenance_ownership_transferred`);
- one typed vehicle or part identity;
- a strictly increasing sequence and previous-event link;
- an idempotency operation UUID;
- server-resolved actor and before/after owner IDs;
- server-owned occurrence/recording timestamps; and
- a bounded, closed context shape for source, region, related vehicle, or discovery method.

Unknown fields and context keys fail validation. Creation is sequence one with no previous event or previous owner. Discovery cannot change custody. Ownership transfer must be authorized by the current owner and must change custody. A chain must begin with creation, preserve one entity identity, contain unique event IDs, remain timestamp ordered, and carry owner continuity from event to event.

## Generated recovery lineage

RecoveryResult is schema v2 in this slice. Every generated vehicle and every generated physical part now receives a deterministic genesis history ID plus a complete matching genesis event body. `RecoveryResultValidator` proves:

- exactly one genesis event exists per generated entity;
- every record history ID resolves to its event body;
- every event uses the recovery audit operation, source, region, owner, and creation time;
- part events link to the awarded vehicle; and
- no duplicate, unrelated, detached, or malformed event can enter the frozen recovery snapshot.

This replaces the previous vehicle-only dangling creation reference and gives generated parts a real creation lineage without changing VehicleRecord or PartRecord schema v2.

## Append-only ledger

`ProvenanceLedgerService` is server-lifetime memory infrastructure. It can atomically register a validated RecoveryResult, index events, return recursively frozen history views, and append a bounded discovery or ownership event.

Append inputs accept only semantic intent fields. They cannot provide event IDs, entity IDs, owners-before, timestamps, sequences, or arbitrary metadata. The service resolves those values from its registered chain and server clock. An exact operation retry returns the original frozen event and projected record; reuse with changed payload is a conflict.

The append is staged and validated before memory state changes. If the configured sink errors or rejects, neither the event nor owner state commits. The service exposes no event update or delete method.

## Custody guardrails

- The record supplied by the authoritative caller must match the registered owner and exact history head.
- Only the current owner may create a discovery or transfer event.
- Discovery records the original discoverer only once.
- A part transfer is rejected while the part is Installed or Pending.
- A vehicle transfer is rejected while it contains installed-part references.
- Successful custody changes increment `previousOwnerCount` exactly once.
- Part projections are copied and validated, so `originalFloat`, wear seeds, matching-number identity, and other collector identity fields remain unchanged.

The descendant atomic-custody branch adds that complete vehicle-plus-installed-parts transaction while retaining this foundation's rejection of unsafe single-entity transfers. Economy settlement and durable persistence remain separate work.

## Scope locks

`ProvenanceInfrastructure` enables contract validation only. There is no RemoteEvent, RemoteFunction, DataStore, production analytics dispatch, sale, trade, auction, restoration mutation, live economy, or runtime connection to the player-facing crane branch. The ledger is not a cross-session persistence claim.
