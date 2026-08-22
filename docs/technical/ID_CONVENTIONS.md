# Stable Identifier Conventions

Internal IDs are immutable machine contracts. Display names and localized text may change without migrations.

## Definition IDs

- lowercase ASCII snake case;
- begin with a letter;
- contain only `a-z`, `0-9`, and `_`;
- 3-64 characters;
- never reused for a different concept.

Examples:

- vehicle: `ironclad_mule_01`
- part: `standard_inline_engine_01`
- repair: `repair_clean_exterior_01`
- tool: `diagnostic_scanner_basic_01`
- currency: `cash`, `scrap_material`
- property: `starter_yard_01`
- contract: `budget_rescue_01`
- analytics event: `vehicle_acquired`
- monetization definition: `business_identity_pack_01`

`Ironclad Mule` is a display name and is invalid as an internal ID.

## Unique instance IDs

Persistent objects use a lowercase domain prefix plus UUID:

- `veh_<uuid>`
- `part_<uuid>`
- `history_<uuid>`
- `op_<uuid>` for transaction/replay identity
- `session_<uuid>` for session ownership and analytics context

Unique IDs are generated only on the server. Clients may echo an ID they legitimately received, but cannot decide or mint authoritative identity.

Foundation generation supports two server-only modes:

- GUID identity for normal authoritative creation;
- namespaced deterministic UUID-shaped identity for reproducible fixtures and auditable seeded generation.

Changing the namespace produces an independent deterministic stream. Reusing the same seed/namespace intentionally reproduces the same identity, so later acquisition services must enforce seed/operation uniqueness before persistence.

## Versioning

Schema version describes serialized structure. Content version describes definition behavior. Event version describes analytics meaning. These versions change independently.
