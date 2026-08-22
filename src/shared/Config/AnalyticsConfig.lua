--!strict

local AnalyticsConfig = {
	MaxProperties = 20,
	MaxStringLength = 128,
	EventVersions = table.freeze({
		foundation_contract_verified = 1,
		session_started = 1,
		vehicle_spawned = 1,
		vehicle_discovered = 1,
		vehicle_inspection_started = 1,
		vehicle_inspection_completed = 1,
		vehicle_acquisition_attempted = 1,
		vehicle_acquired = 1,
		vehicle_acquisition_rejected = 1,
		vehicle_state_changed = 1,
		first_vehicle_acquired = 1,
	}),
	PropertySchemas = table.freeze({
		foundation_contract_verified = table.freeze({ test_count = "non_negative_integer" }),
		session_started = table.freeze({ is_new_player = "boolean?", entry_point = "definition_id?" }),
		vehicle_spawned = table.freeze({ vehicle_id = "vehicle_id", vehicle_definition_id = "definition_id", source_definition_id = "definition_id" }),
		vehicle_discovered = table.freeze({ vehicle_id = "vehicle_id", vehicle_definition_id = "definition_id", source_definition_id = "definition_id" }),
		vehicle_inspection_started = table.freeze({ vehicle_id = "vehicle_id", vehicle_definition_id = "definition_id", discovery_age_seconds = "non_negative_number?" }),
		vehicle_inspection_completed = table.freeze({ vehicle_id = "vehicle_id", vehicle_definition_id = "definition_id", duration_seconds = "non_negative_number", revealed_trait_count = "non_negative_integer" }),
		vehicle_acquisition_attempted = table.freeze({ vehicle_id = "vehicle_id", vehicle_definition_id = "definition_id", acquisition_method_definition_id = "definition_id", price_amount = "non_negative_integer", currency_definition_id = "definition_id" }),
		vehicle_acquired = table.freeze({ vehicle_id = "vehicle_id", vehicle_definition_id = "definition_id", acquisition_method_definition_id = "definition_id", price_amount = "non_negative_integer", currency_definition_id = "definition_id", operation_id = "operation_id" }),
		vehicle_acquisition_rejected = table.freeze({ vehicle_id = "vehicle_id", vehicle_definition_id = "definition_id", reason_definition_id = "definition_id" }),
		vehicle_state_changed = table.freeze({ vehicle_id = "vehicle_id", from_state = "vehicle_state", to_state = "vehicle_state", operation_id = "operation_id?" }),
		first_vehicle_acquired = table.freeze({ vehicle_id = "vehicle_id", vehicle_definition_id = "definition_id", elapsed_seconds = "non_negative_number" }),
	}),
}

return table.freeze(AnalyticsConfig)
