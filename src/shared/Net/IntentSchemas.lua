--!strict

local IntentSchemas = {
	request_experience_state = table.freeze({
		version = 1,
		arguments = table.freeze({}),
	}),
	view_recovery_source = table.freeze({
		version = 1,
		arguments = table.freeze({
			poolId = table.freeze({ required = true, valueType = "string", validator = "definition_id" }),
		}),
	}),
	request_crane_recovery = table.freeze({
		version = 1,
		arguments = table.freeze({
			operationId = table.freeze({ required = true, valueType = "string", validator = "operation_id" }),
			poolId = table.freeze({ required = true, valueType = "string", validator = "definition_id" }),
			reducedMotion = table.freeze({ required = true, valueType = "boolean", validator = "boolean" }),
		}),
	}),
	request_reveal_skip = table.freeze({
		version = 1,
		arguments = table.freeze({
			recoveryOperationId = table.freeze({ required = true, valueType = "string", validator = "operation_id" }),
		}),
	}),
	request_store_vehicle = table.freeze({
		version = 1,
		arguments = table.freeze({
			operationId = table.freeze({ required = true, valueType = "string", validator = "operation_id" }),
			recoveryOperationId = table.freeze({ required = true, valueType = "string", validator = "operation_id" }),
		}),
	}),
	request_quick_sell_vehicle = table.freeze({
		version = 1,
		arguments = table.freeze({
			operationId = table.freeze({ required = true, valueType = "string", validator = "operation_id" }),
			recoveryOperationId = table.freeze({ required = true, valueType = "string", validator = "operation_id" }),
		}),
	}),
	request_property_upgrade = table.freeze({
		version = 1,
		arguments = table.freeze({
			operationId = table.freeze({ required = true, valueType = "string", validator = "operation_id" }),
			upgradeId = table.freeze({ required = true, valueType = "string", validator = "definition_id" }),
		}),
	}),
	request_purchase_vehicle = table.freeze({
		version = 1,
		arguments = table.freeze({
			operationId = table.freeze({ required = true, valueType = "string", validator = "operation_id" }),
			vehicleId = table.freeze({ required = true, valueType = "string", validator = "vehicle_id" }),
		}),
	}),
}

return table.freeze(IntentSchemas)

