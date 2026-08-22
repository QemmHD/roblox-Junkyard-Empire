# Analytics Contract

Analytics events use stable lowercase names and independent integer versions. Common server context includes timestamp, optional user ID, session UUID, build version, and a bounded flat property map.

The validator allows at most 20 properties, rejects unknown properties, caps strings at 128 characters, rejects nested data, and enforces the per-event property types below. IDs are canonical definition IDs or typed UUIDs; no secrets, arbitrary personal data, or free-form player text are accepted.

## Foundation events

- `foundation_contract_verified` v1: required `test_count` (non-negative integer).
- `session_started` v1: optional `is_new_player` (boolean), `entry_point` (definition ID).

## First-loop dictionary

- `vehicle_spawned` v1: required `vehicle_id`, `vehicle_definition_id`, `source_definition_id`.
- `vehicle_discovered` v1: required `vehicle_id`, `vehicle_definition_id`, `source_definition_id`.
- `vehicle_inspection_started` v1: required `vehicle_id`, `vehicle_definition_id`; optional `discovery_age_seconds`.
- `vehicle_inspection_completed` v1: required `vehicle_id`, `vehicle_definition_id`, `duration_seconds`, `revealed_trait_count`.
- `vehicle_acquisition_attempted` v1: required `vehicle_id`, `vehicle_definition_id`, `acquisition_method_definition_id`, `price_amount`, `currency_definition_id`.
- `vehicle_acquired` v1: required attempted-event properties plus `operation_id`.
- `vehicle_acquisition_rejected` v1: required `vehicle_id`, `vehicle_definition_id`, `reason_definition_id`.
- `vehicle_state_changed` v1: required `vehicle_id`, `from_state`, `to_state`; optional `operation_id`.
- `first_vehicle_acquired` v1: required `vehicle_id`, `vehicle_definition_id`, `elapsed_seconds`.

Durations are finite non-negative numbers. Counts and prices are non-negative integers. State values must match the canonical VehicleTypes state machine. Rejection reasons and acquisition methods are bounded definition IDs rather than prose.

Changing an event's meaning or property contract requires a new event version. Do not silently reinterpret an existing version.

## Phase 3 recovery presentation dictionary

- `terminal_opened` v1: required `terminal_id`.
- `recovery_source_viewed` v1: required `pool_id`.
- `recovery_started` v1: required `pool_id`, `cost_amount`, `currency_definition_id`, and `is_second_recovery`.
- `recovery_committed` v1: required `operation_id`, `vehicle_id`, `pool_id`, and `rarity_tier`.
- `reveal_started` v1: required `operation_id` and `reduced_motion`.
- `reveal_skipped` and `reveal_completed` v1: required `operation_id`.
- `crane_delivery_started` and `crane_delivery_completed` v1: required `operation_id` and `vehicle_id`.
- `vehicle_stored` v1: required `vehicle_id`, `recovery_operation_id`, `storage_used`, and `storage_capacity`.
- `vehicle_quick_sold` v1: required `vehicle_id`, `recovery_operation_id`, `amount`, and `currency_definition_id`.
- `second_recovery_started` v1: required `pool_id`.
- `property_upgrade_purchased` v1: required `operation_id`, `upgrade_id`, `cost_amount`, and `currency_definition_id`.

All Phase 3 events pass through the same strict property validator and an injected development-memory sink. They do not leave the Studio server.

`AnalyticsDispatcher` targets only injected test sinks. `FeatureFlags.AnalyticsDispatch` remains false, so no production analytics API is called.
