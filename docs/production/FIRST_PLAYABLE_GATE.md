# Master Roadmap Gates

## Current bounded milestone: Phase 1 Foundation

Build `0.3.0-master-foundation` may include only:

- typed shared schemas;
- one fictional vehicle-family definition;
- initial part definitions and compatibility slots;
- unique vehicle and part instance records;
- server-owned IDs and deterministic RNG streams;
- persistence interfaces, session-lock semantics, and deterministic migrations with no real DataStore;
- idempotent transaction records and replay/concurrency protection;
- validators, fixtures, documentation, and test infrastructure.

It must not create a terminal, crane, map, client UI, remotes, part loot rolls, float probability curves, restoration, selling, scrapping, auctions, towing, commerce, production analytics, real persistence, or multiplayer gameplay.

## Phase 1 exit gate

- Every definition and registry cross-reference validates.
- Vehicle and part v1 fixtures migrate deterministically to v2 without mutating source data.
- Same seed/namespace reproduces RNG and deterministic fixture identity; distinct streams and fixture seeds remain distinct.
- Unique part identity stores permanent original float and wear seeds separately from mechanical/restoration state.
- Domain and persistence boundaries reject original-float or origin mutation.
- Identical transaction retry cannot rerun settlement; concurrent duplicate and operation-ID payload reuse fail safely.
- Persistence adapter interface covers profiles, vehicles, parts, transaction logs, session locks, and heartbeat ownership.
- All prior baseline/contract/core-domain regressions and new foundation tests pass in a real Studio server run.
- No unexpected Output warning/error, remote, runtime Workspace object, real persistence, commerce, or saved Studio pollution exists.
- Filesystem/Studio source parity and Git cleanliness are proven.

## Exact next phase after owner approval

Phase 2 begins with a server-only WreckPool definition/validator and deterministic probability-selection simulation before any terminal UI or crane art. It then adds the terminal intent, preselected server result, bounded reveal presentation, reusable crane delivery state machine, and delivery recovery/failsafe. It may not add inspection parts, floats, restoration, selling, garage progression, or the full map.

No automated Phase 1 pass authorizes Phase 2 by itself.
