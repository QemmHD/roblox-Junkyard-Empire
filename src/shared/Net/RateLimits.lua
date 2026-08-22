--!strict

local RateLimits = {
	request_purchase_vehicle = table.freeze({
		capacity = 2,
		refillPerSecond = 0.5,
	}),
}

return table.freeze(RateLimits)

