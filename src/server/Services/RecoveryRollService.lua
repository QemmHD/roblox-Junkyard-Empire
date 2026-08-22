--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local RecoveryRarityTypes = require(Shared.Types.RecoveryRarityTypes)
local DeterministicRng = require(Shared.Util.DeterministicRng)
local ErrorCodes = require(Shared.Util.ErrorCodes)
local Result = require(Shared.Util.Result)
local ValueValidator = require(Shared.Validation.ValueValidator)
local WreckPoolValidator = require(Shared.Validation.WreckPoolValidator)
local FloatGenerationService = require(script.Parent.FloatGenerationService)
local PartGenerationService = require(script.Parent.PartGenerationService)
local RecoveryValuationService = require(script.Parent.RecoveryValuationService)
local SalvageGuaranteeService = require(script.Parent.SalvageGuaranteeService)
local WeightedSelectionService = require(script.Parent.WeightedSelectionService)

local RecoveryRollService = {}

local eligibilityCache = setmetatable({}, { __mode = "k" })

local function clamp(value: number): number
	return math.max(0, math.min(1, value))
end

local function eligibleTrims(pool: any, vehicleDefinitionId: string, minimumRarityTier: string?): {any}
	local cacheKey = vehicleDefinitionId .. ":" .. (minimumRarityTier or "any")
	local cached = eligibilityCache[pool]
	if cached and cached[cacheKey] then return cached[cacheKey] end
	local result = {}
	local minimumRank = if minimumRarityTier then RecoveryRarityTypes.rank(minimumRarityTier) else 0
	for _, trim in pool.trimWeights do
		if trim.vehicleDefinitionId == vehicleDefinitionId and RecoveryRarityTypes.rank(trim.rarityTier) >= minimumRank then
			table.insert(result, trim)
		end
	end
	if cached == nil then cached = {} eligibilityCache[pool] = cached end
	cached[cacheKey] = result
	return result
end

local function eligibleFamilies(pool: any, minimumRarityTier: string?): {any}
	if minimumRarityTier == nil then return pool.vehicleFamilyWeights end
	local result = {}
	for _, family in pool.vehicleFamilyWeights do
		if #eligibleTrims(pool, family.vehicleDefinitionId, minimumRarityTier) > 0 then
			table.insert(result, family)
		end
	end
	return result
end

local function rollCandidate(pool: any, seed: number, registry: any, directive: any, attempt: number)
	local poolSeed = DeterministicRng.deriveSeed(seed, string.format("wreck_pool:%s:v%d", pool.poolId, pool.version))
	local effectiveSeed = if attempt == 1 then poolSeed else DeterministicRng.deriveSeed(poolSeed, "guarantee_candidate:" .. tostring(attempt))
	local familyEntries = eligibleFamilies(pool, directive.minimumRarityTier)
	if #familyEntries == 0 then return Result.err(ErrorCodes.INVALID_STATE, "error.recovery_roll.guarantee_unreachable") end
	local family = WeightedSelectionService.selectValidated(familyEntries, effectiveSeed, "wreck_family")
	if not family.ok then return family end
	local vehicleDefinition = registry.vehicles[family.value.vehicleDefinitionId]
	if vehicleDefinition == nil then return Result.err(ErrorCodes.NOT_FOUND, "error.recovery_roll.vehicle") end
	local trimEntries = eligibleTrims(pool, vehicleDefinition.definitionId, directive.minimumRarityTier)
	local trim = WeightedSelectionService.selectValidated(trimEntries, effectiveSeed, "wreck_trim")
	if not trim.ok then return trim end
	local overallFloat = FloatGenerationService.generateValidated(pool.conditionDistribution, effectiveSeed, "wreck_float:vehicle")
	if not overallFloat.ok then return overallFloat end
	local severeDamage = DeterministicRng.new(effectiveSeed, "wreck_damage:severe"):nextBoolean(pool.severeDamageProbability)
	local history = WeightedSelectionService.selectValidated(pool.specialHistoryWeights, effectiveSeed, "wreck_history")
	if not history.ok then return history end
	local partBlueprints = PartGenerationService.rollBlueprints(vehicleDefinition, pool, effectiveSeed, registry, severeDamage)
	if not partBlueprints.ok then return partBlueprints end

	local condition = {}
	for _, zoneDefinitionId in vehicleDefinition.conditionZoneDefinitionIds do
		local zoneNoise = DeterministicRng.new(effectiveSeed, "wreck_damage:zone:" .. zoneDefinitionId):nextNumber()
		local zoneFloat = clamp(overallFloat.value * 0.82 + zoneNoise * 0.18 + (if severeDamage then 0.12 else 0))
		condition[zoneDefinitionId] = 1 - zoneFloat
	end
	local yearRng = DeterministicRng.new(effectiveSeed, "wreck_configuration:year")
	local productionYear = yearRng:nextInteger(vehicleDefinition.productionYearMinimum, vehicleDefinition.productionYearMaximum)
	local colorRng = DeterministicRng.new(effectiveSeed, "wreck_configuration:color")
	local colorDefinitionId = vehicleDefinition.colorDefinitionIds[colorRng:nextInteger(1, #vehicleDefinition.colorDefinitionIds)]
	local age = math.max(1, 2026 - productionYear)
	local mileageRng = DeterministicRng.new(effectiveSeed, "wreck_damage:mileage")
	local mileage = math.floor(age * (1_900 + 5_100 * mileageRng:nextNumber()) * (0.72 + overallFloat.value * 0.75))

	local blueprint = {
		seed = seed,
		effectiveSeed = effectiveSeed,
		attempt = attempt,
		vehicleDefinition = vehicleDefinition,
		family = family.value,
		trim = trim.value,
		history = history.value,
		overallFloat = overallFloat.value,
		conditionBandId = FloatGenerationService.classify(overallFloat.value),
		severeDamage = severeDamage,
		condition = condition,
		productionYear = productionYear,
		colorDefinitionId = colorDefinitionId,
		mileage = mileage,
		partBlueprints = partBlueprints.value,
	}
	blueprint.preliminaryValue = RecoveryValuationService.estimate(pool, vehicleDefinition, blueprint, registry)
	-- Recovery rarity describes only the rolled vehicle/configuration. History and
	-- rare components remain independent dimensions and never silently promote it.
	local resultTier = RecoveryRarityTypes.maximum(family.value.rarityTier, trim.value.rarityTier)
	blueprint.resultRarityTier = resultTier
	return Result.ok(blueprint)
end

function RecoveryRollService.rollValidated(pool: any, seed: number, registry: any, guaranteeState: any)
	local directive = SalvageGuaranteeService.getDirective(pool, guaranteeState)
	if not directive.ok then return directive end
	local best = nil
	local attemptsUsed = 0
	local maximumAttempts = if directive.value.minimumPreliminaryValue ~= nil then directive.value.maximumCandidateAttempts else 1
	for attempt = 1, maximumAttempts do
		local candidate = rollCandidate(pool, seed, registry, directive.value, attempt)
		if not candidate.ok then return candidate end
		attemptsUsed = attempt
		if best == nil or candidate.value.preliminaryValue.estimatedValue > best.preliminaryValue.estimatedValue then
			best = candidate.value
		end
		if directive.value.minimumPreliminaryValue == nil
			or candidate.value.preliminaryValue.estimatedValue >= directive.value.minimumPreliminaryValue then
			best = candidate.value
			break
		end
	end
	best.guaranteeDirective = directive.value
	best.guaranteeAttemptsUsed = attemptsUsed
	local updatedState = SalvageGuaranteeService.update(pool, guaranteeState, best.resultRarityTier, best.preliminaryValue.estimatedValue)
	if not updatedState.ok then return updatedState end
	return Result.ok({ blueprint = best, guaranteeStateAfter = updatedState.value })
end

function RecoveryRollService.rollBlueprint(pool: any, seed: number, registry: any, guaranteeState: any)
	local validation = WreckPoolValidator.validateAgainstRegistry(pool, registry)
	if not validation.ok then return validation end
	if not ValueValidator.isNonNegativeInteger(seed) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.recovery_roll.seed")
	end
	return RecoveryRollService.rollValidated(pool, seed, registry, guaranteeState)
end

return table.freeze(RecoveryRollService)
