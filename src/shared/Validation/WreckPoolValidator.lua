--!strict

local WreckPoolDefinitionTypes = require(script.Parent.Parent.Types.WreckPoolDefinitionTypes)
local RecoveryRarityTypes = require(script.Parent.Parent.Types.RecoveryRarityTypes)
local PartTypes = require(script.Parent.Parent.Types.PartTypes)
local ErrorCodes = require(script.Parent.Parent.Util.ErrorCodes)
local Id = require(script.Parent.Parent.Util.Id)
local Result = require(script.Parent.Parent.Util.Result)
local ValueValidator = require(script.Parent.ValueValidator)
local FloatDistributionValidator = require(script.Parent.FloatDistributionValidator)

local WreckPoolValidator = {}

local function normalized(value: any): boolean
	return ValueValidator.isFiniteNumber(value) and value >= 0 and value <= 1
end

local function positiveWeight(value: any): boolean
	return ValueValidator.isFiniteNumber(value) and value > 0 and value <= 1_000_000_000
end

local function validateWeightedEntries(entries: any, validateEntry: (any) -> boolean): boolean
	if not ValueValidator.isArray(entries) or #entries == 0 then return false end
	local seen = {}
	for _, entry in entries do
		if type(entry) ~= "table" or not Id.isDefinitionId(entry.entryId) or seen[entry.entryId]
			or not positiveWeight(entry.weight) or not validateEntry(entry) then
			return false
		end
		seen[entry.entryId] = true
	end
	return true
end

local function validExpectedRanges(value: any): boolean
	if type(value) ~= "table" then return false end
	local count = 0
	for metricId, range in value do
		count += 1
		if not Id.isDefinitionId(metricId) or type(range) ~= "table"
			or not ValueValidator.isFiniteNumber(range.minimum)
			or not ValueValidator.isFiniteNumber(range.maximum)
			or range.minimum > range.maximum then
			return false
		end
	end
	return count >= 8
end

function WreckPoolValidator.validate(pool: any)
	if type(pool) ~= "table"
		or pool.schemaVersion ~= WreckPoolDefinitionTypes.CURRENT_SCHEMA_VERSION
		or not Id.isDefinitionId(pool.poolId)
		or not ValueValidator.isNonNegativeInteger(pool.version) or pool.version < 1
		or not Id.isLocalizationKey(pool.displayNameKey)
		or not ValueValidator.isNonNegativeInteger(pool.accessTier) or pool.accessTier < 1
		or not ValueValidator.isNonNegativeInteger(pool.baseCost) or pool.baseCost < 1
		or not Id.isDefinitionId(pool.currencyDefinitionId)
		or not Id.isDefinitionId(pool.sourceRegionDefinitionId) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.wreck_pool.identity")
	end

	if not validateWeightedEntries(pool.vehicleFamilyWeights, function(entry)
		return Id.isDefinitionId(entry.vehicleDefinitionId) and RecoveryRarityTypes.isTier(entry.rarityTier)
	end) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.wreck_pool.vehicle_weights")
	end
	if not validateWeightedEntries(pool.trimWeights, function(entry)
		return Id.isDefinitionId(entry.vehicleDefinitionId)
			and Id.isDefinitionId(entry.trimDefinitionId)
			and RecoveryRarityTypes.isTier(entry.rarityTier)
			and ValueValidator.isFiniteNumber(entry.valueMultiplier)
			and entry.valueMultiplier > 0 and entry.valueMultiplier <= 10
	end) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.wreck_pool.trim_weights")
	end
	if not validateWeightedEntries(pool.originalityWeights, function(entry)
		return PartTypes.isOriginalityType(entry.originalityType)
	end) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.wreck_pool.originality_weights")
	end
	if not validateWeightedEntries(pool.specialHistoryWeights, function(entry)
		return Id.isDefinitionId(entry.historyDefinitionId)
			and RecoveryRarityTypes.isTier(entry.rarityTier)
			and ValueValidator.isFiniteNumber(entry.valueMultiplier)
			and entry.valueMultiplier > 0 and entry.valueMultiplier <= 10
	end) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.wreck_pool.history_weights")
	end

	for _, distribution in { pool.conditionDistribution, pool.partFloatDistribution, pool.partQualityDistribution } do
		local validation = FloatDistributionValidator.validate(distribution)
		if not validation.ok then return validation end
	end
	if not normalized(pool.rarePartChance)
		or not normalized(pool.missingPartProbability)
		or not normalized(pool.severeDamageProbability)
		or not normalized(pool.matchingNumbersChance)
		or not ValueValidator.isNonNegativeInteger(pool.minimumRewardValue)
		or not ValueValidator.isNonNegativeInteger(pool.maximumRewardValue)
		or pool.minimumRewardValue > pool.maximumRewardValue then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.wreck_pool.bounds")
	end

	local guarantee = pool.guarantee
	if type(guarantee) ~= "table" or type(guarantee.enabled) ~= "boolean"
		or not RecoveryRarityTypes.isTier(guarantee.minimumRarityTier)
		or not ValueValidator.isNonNegativeInteger(guarantee.rareAfterRecoveries) or guarantee.rareAfterRecoveries < 1
		or not ValueValidator.isNonNegativeInteger(guarantee.highValueThreshold)
		or (guarantee.highValueAfterRecoveries ~= nil and (not ValueValidator.isNonNegativeInteger(guarantee.highValueAfterRecoveries) or guarantee.highValueAfterRecoveries < 1))
		or not ValueValidator.isNonNegativeInteger(guarantee.maximumCandidateAttempts)
		or guarantee.maximumCandidateAttempts < 1 or guarantee.maximumCandidateAttempts > 16 then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.wreck_pool.guarantee")
	end

	local planning = pool.planning
	if type(planning) ~= "table" or not normalized(planning.quickSellMultiplier)
		or planning.quickSellMultiplier <= 0
		or not ValueValidator.isNonNegativeInteger(planning.jackpotValueThreshold)
		or planning.jackpotValueThreshold < 1
		or not ValueValidator.isNonNegativeInteger(planning.minimumSimulationRecoveries)
		or planning.minimumSimulationRecoveries < 100_000
		or not validExpectedRanges(planning.expectedRanges) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.wreck_pool.planning")
	end

	return Result.ok(pool)
end

function WreckPoolValidator.validateAgainstRegistry(pool: any, registry: any)
	local validation = WreckPoolValidator.validate(pool)
	if not validation.ok then return validation end
	if type(registry) ~= "table" or type(registry.vehicles) ~= "table" or type(registry.parts) ~= "table" then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.wreck_pool.registry")
	end
	local poolVehicles = {}
	for _, family in pool.vehicleFamilyWeights do
		local vehicle = registry.vehicles[family.vehicleDefinitionId]
		if vehicle == nil then return Result.err(ErrorCodes.NOT_FOUND, "error.wreck_pool.vehicle_reference") end
		poolVehicles[family.vehicleDefinitionId] = vehicle
	end
	local vehiclesWithTrim = {}
	local guaranteeTierAvailable = false
	for _, trim in pool.trimWeights do
		local vehicle = poolVehicles[trim.vehicleDefinitionId]
		if vehicle == nil then return Result.err(ErrorCodes.VALIDATION_FAILED, "error.wreck_pool.trim_vehicle") end
		local found = false
		for _, trimDefinitionId in vehicle.trimDefinitionIds do
			if trimDefinitionId == trim.trimDefinitionId then found = true break end
		end
		if not found then return Result.err(ErrorCodes.NOT_FOUND, "error.wreck_pool.trim_reference") end
		vehiclesWithTrim[trim.vehicleDefinitionId] = true
		if RecoveryRarityTypes.rank(trim.rarityTier) >= RecoveryRarityTypes.rank(pool.guarantee.minimumRarityTier) then
			guaranteeTierAvailable = true
		end
	end
	for vehicleDefinitionId in poolVehicles do
		if not vehiclesWithTrim[vehicleDefinitionId] then
			return Result.err(ErrorCodes.VALIDATION_FAILED, "error.wreck_pool.missing_trim")
		end
	end
	if pool.guarantee.enabled and not guaranteeTierAvailable then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.wreck_pool.unreachable_guarantee")
	end
	return Result.ok(pool)
end

return table.freeze(WreckPoolValidator)
