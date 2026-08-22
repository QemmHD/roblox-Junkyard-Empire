--!strict

local WreckPoolDefinitionTypes = {
	CURRENT_SCHEMA_VERSION = 1,
}

export type VehicleFamilyWeight = {
	entryId: string,
	vehicleDefinitionId: string,
	weight: number,
	rarityTier: string,
}

export type TrimWeight = {
	entryId: string,
	vehicleDefinitionId: string,
	trimDefinitionId: string,
	weight: number,
	rarityTier: string,
	valueMultiplier: number,
}

export type OriginalityWeight = {
	entryId: string,
	originalityType: string,
	weight: number,
}

export type SpecialHistoryWeight = {
	entryId: string,
	historyDefinitionId: string,
	weight: number,
	rarityTier: string,
	valueMultiplier: number,
}

export type GuaranteeConfiguration = {
	enabled: boolean,
	minimumRarityTier: string,
	rareAfterRecoveries: number,
	highValueThreshold: number,
	highValueAfterRecoveries: number?,
	maximumCandidateAttempts: number,
}

export type WreckPoolDefinition = {
	schemaVersion: number,
	poolId: string,
	version: number,
	displayNameKey: string,
	accessTier: number,
	baseCost: number,
	currencyDefinitionId: string,
	sourceRegionDefinitionId: string,
	vehicleFamilyWeights: {VehicleFamilyWeight},
	trimWeights: {TrimWeight},
	conditionDistribution: any,
	partFloatDistribution: any,
	partQualityDistribution: any,
	originalityWeights: {OriginalityWeight},
	specialHistoryWeights: {SpecialHistoryWeight},
	rarePartChance: number,
	missingPartProbability: number,
	severeDamageProbability: number,
	matchingNumbersChance: number,
	minimumRewardValue: number,
	maximumRewardValue: number,
	guarantee: GuaranteeConfiguration,
	planning: {
		quickSellMultiplier: number,
		jackpotValueThreshold: number,
		minimumSimulationRecoveries: number,
		expectedRanges: {[string]: { minimum: number, maximum: number }},
	},
}

return table.freeze(WreckPoolDefinitionTypes)
