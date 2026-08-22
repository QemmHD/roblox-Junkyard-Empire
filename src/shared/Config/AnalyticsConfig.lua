--!strict

local AnalyticsConfig = {
	MaxProperties = 20,
	MaxStringLength = 128,
	EventVersions = table.freeze({
		foundation_contract_verified = 1,
		session_started = 1,
	}),
}

return table.freeze(AnalyticsConfig)

