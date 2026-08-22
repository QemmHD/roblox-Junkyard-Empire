# Analytics Contract

Analytics events use stable lowercase names and independent integer versions. Common context includes server timestamp, optional user ID, session UUID, build version, and a bounded flat property map.

Phase 0 registers only:

- `foundation_contract_verified` version 1;
- `session_started` version 1.

Future gameplay events are not registered until their owning feature exists. Reusing an existing event name for a different meaning is prohibited; change the event version instead.

Properties are flat, bounded, low-cardinality primitives. Arbitrary nested objects, functions, Instances, secrets, free-form personal data, and long strings are rejected.

`AnalyticsDispatcher` currently targets only injected test sinks. `FeatureFlags.AnalyticsDispatch` remains false, so no Roblox analytics API is called.

