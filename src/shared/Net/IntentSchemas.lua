--!strict

local IntentSchemas = {
	request_purchase_vehicle = table.freeze({
		version = 1,
		arguments = table.freeze({
			operationId = table.freeze({ required = true, valueType = "string", validator = "operation_id" }),
			vehicleId = table.freeze({ required = true, valueType = "string", validator = "vehicle_id" }),
		}),
	}),
}

return table.freeze(IntentSchemas)

