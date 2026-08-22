--!strict

local RecoveryValuationService = {}

local ORIGINALITY_MULTIPLIERS = {
	FactoryOriginal = 1.18,
	PeriodCorrect = 1.05,
	OEMReplacement = 0.98,
	Reproduction = 0.82,
	Aftermarket = 0.88,
	Custom = 0.78,
}

local function clamp(value: number, minimum: number, maximum: number): number
	return math.max(minimum, math.min(maximum, value))
end

function RecoveryValuationService.estimate(pool: any, vehicleDefinition: any, blueprint: any, registry: any)
	local existingParts = 0
	local originalParts = 0
	local matchingParts = 0
	local rareParts = 0
	local totalMechanicalHealth = 0
	local partValue = 0
	for _, part in blueprint.partBlueprints do
		if part.exists then
			existingParts += 1
			totalMechanicalHealth += part.mechanicalHealth
			if part.originalityType == "FactoryOriginal" then originalParts += 1 end
			if part.matchingNumbers then matchingParts += 1 end
			if part.rareVariant then rareParts += 1 end
			local definition = registry.parts[part.definitionId]
			local preservation = 1 - part.originalFloat
			local originalityMultiplier = ORIGINALITY_MULTIPLIERS[part.originalityType] or 0.8
			local collectibleMultiplier = 0.62 + preservation * 0.38 * definition.collectorDemand
			local mechanicalMultiplier = 0.35 + part.mechanicalHealth * 0.65
			local identityMultiplier = (if part.matchingNumbers then 1.22 else 1) * (if part.rareVariant then 1.45 else 1)
			partValue += definition.baseValue * collectibleMultiplier * mechanicalMultiplier * originalityMultiplier * identityMultiplier
		end
	end
	local slotCount = #vehicleDefinition.partSlots
	local completeness = if slotCount > 0 then existingParts / slotCount else 0
	local mechanicalHealth = if existingParts > 0 then totalMechanicalHealth / existingParts else 0
	local vehicleConditionMultiplier = 0.32 + (1 - blueprint.overallFloat) * 0.78
	local completenessMultiplier = 0.34 + completeness * 0.66
	local severeDamageMultiplier = if blueprint.severeDamage then 0.72 else 1
	local vehicleValue = vehicleDefinition.baseValue
		* blueprint.trim.valueMultiplier
		* blueprint.history.valueMultiplier
		* vehicleConditionMultiplier
		* completenessMultiplier
		* severeDamageMultiplier
	local rawValue = vehicleValue + partValue
	local estimatedValue = math.floor(clamp(rawValue, pool.minimumRewardValue, pool.maximumRewardValue) + 0.5)
	local estimatedMinimum = math.floor(estimatedValue * 0.88)
	local estimatedMaximum = math.ceil(estimatedValue * 1.12)
	local quickSellValue = math.floor(estimatedValue * pool.planning.quickSellMultiplier + 0.5)
	return {
		estimatedValue = estimatedValue,
		estimatedMinimum = estimatedMinimum,
		estimatedMaximum = estimatedMaximum,
		unclampedValue = math.floor(rawValue + 0.5),
		quickSellValue = quickSellValue,
		recoveryCost = pool.baseCost,
		immediateProfit = estimatedValue - pool.baseCost,
		quickSellProfit = quickSellValue - pool.baseCost,
		completeness = completeness,
		mechanicalHealth = mechanicalHealth,
		originalPartCount = originalParts,
		matchingPartCount = matchingParts,
		rarePartCount = rareParts,
		partCount = existingParts,
		slotCount = slotCount,
	}
end

return table.freeze(RecoveryValuationService)
