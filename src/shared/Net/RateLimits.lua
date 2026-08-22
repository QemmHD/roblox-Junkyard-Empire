--!strict

local RateLimits = {
	request_experience_state = table.freeze({ capacity = 8, refillPerSecond = 2 }),
	view_recovery_source = table.freeze({ capacity = 12, refillPerSecond = 4 }),
	request_crane_recovery = table.freeze({ capacity = 2, refillPerSecond = 0.25 }),
	request_reveal_skip = table.freeze({ capacity = 3, refillPerSecond = 1 }),
	request_store_vehicle = table.freeze({ capacity = 2, refillPerSecond = 0.5 }),
	request_quick_sell_vehicle = table.freeze({ capacity = 2, refillPerSecond = 0.5 }),
	request_property_upgrade = table.freeze({ capacity = 2, refillPerSecond = 0.25 }),
	request_purchase_vehicle = table.freeze({
		capacity = 2,
		refillPerSecond = 0.5,
	}),
}

return table.freeze(RateLimits)

