--!strict

local SalvageGuaranteeTypes = {
	CURRENT_SCHEMA_VERSION = 1,
}

export type PoolCounter = {
	recoveriesSinceRare: number,
	recoveriesSinceHighValue: number,
}

export type GuaranteeState = {
	schemaVersion: number,
	poolCounters: {[string]: PoolCounter},
}

export type GuaranteeDirective = {
	activated: boolean,
	minimumRarityTier: string?,
	minimumPreliminaryValue: number?,
	maximumCandidateAttempts: number,
	reasons: {string},
}

return table.freeze(SalvageGuaranteeTypes)
