--!strict

export type CollectorFloatMetrics = {
	schemaVersion: number,
	originalFloat: number,
	definitionMinimum: number,
	definitionMaximum: number,
	allowedRange: number,
	normalizedFloat: number,
	distanceFromMinimum: number,
	floatPercentile: number,
	absoluteConditionBandId: string,
	estimatedRarityBandId: string,
}

local CollectorFloatTypes = {
	CURRENT_SCHEMA_VERSION = 1,
}

return table.freeze(CollectorFloatTypes)
