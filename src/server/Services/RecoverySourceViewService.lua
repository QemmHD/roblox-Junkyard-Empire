--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local PhaseThreeConfig = require(Shared.Config.PhaseThreeConfig)
local RecoveryRarityTypes = require(Shared.Types.RecoveryRarityTypes)
local ErrorCodes = require(Shared.Util.ErrorCodes)
local Result = require(Shared.Util.Result)

local RecoverySourceViewService = {}

local function roundedPercent(value: number): number
	return math.floor(value * 1_000 + 0.5) / 10
end

local function trimWeightsForFamily(pool: any, vehicleDefinitionId: string): ({any}, number)
	local trims = {}
	local total = 0
	for _, trim in pool.trimWeights do
		if trim.vehicleDefinitionId == vehicleDefinitionId then
			table.insert(trims, trim)
			total += trim.weight
		end
	end
	return trims, total
end

local function deriveRarityOdds(pool: any): any
	local familyWeightTotal = 0
	for _, family in pool.vehicleFamilyWeights do familyWeightTotal += family.weight end
	local byTier: {[string]: number} = {}
	for _, family in pool.vehicleFamilyWeights do
		local trims, trimTotal = trimWeightsForFamily(pool, family.vehicleDefinitionId)
		if familyWeightTotal > 0 and trimTotal > 0 then
			local familyProbability = family.weight / familyWeightTotal
			for _, trim in trims do
				local tier = RecoveryRarityTypes.maximum(family.rarityTier, trim.rarityTier)
				byTier[tier] = (byTier[tier] or 0) + familyProbability * trim.weight / trimTotal
			end
		end
	end
	local ordered = {}
	for _, tier in RecoveryRarityTypes.TIERS do
		if byTier[tier] ~= nil then
			table.insert(ordered, {
				tier = tier,
				definitionId = string.lower(tier),
				percent = roundedPercent(byTier[tier]),
			})
		end
	end
	return ordered
end

function RecoverySourceViewService.describe(pool: any, guaranteeState: any, accessTier: number)
	local presentation = PhaseThreeConfig.SourcePresentation[pool.poolId]
	if presentation == nil then
		return Result.err(ErrorCodes.NOT_FOUND, "error.recovery_source.presentation")
	end
	local counters = guaranteeState.poolCounters[pool.poolId] or {
		recoveriesSinceRare = 0,
		recoveriesSinceHighValue = 0,
	}
	local guaranteeRemaining = math.max(0, pool.guarantee.rareAfterRecoveries - counters.recoveriesSinceRare)
	return Result.ok({
		poolId = pool.poolId,
		displayName = presentation.displayName,
		shortName = presentation.shortName,
		segment = presentation.segment,
		tone = presentation.tone,
		character = presentation.character,
		detail = presentation.detail,
		baseCost = pool.baseCost,
		currencyDefinitionId = pool.currencyDefinitionId,
		accessTier = pool.accessTier,
		accessible = accessTier >= pool.accessTier,
		rarityOdds = deriveRarityOdds(pool),
		severeDamagePercent = roundedPercent(pool.severeDamageProbability),
		missingPartPercent = roundedPercent(pool.missingPartProbability),
		rarePartPercent = roundedPercent(pool.rarePartChance),
		quickSellPercent = roundedPercent(pool.planning.quickSellMultiplier),
		guarantee = {
			enabled = pool.guarantee.enabled,
			minimumRarityTier = pool.guarantee.minimumRarityTier,
			rareAfterRecoveries = pool.guarantee.rareAfterRecoveries,
			recoveriesSinceRare = counters.recoveriesSinceRare,
			recoveriesRemaining = guaranteeRemaining,
			active = pool.guarantee.enabled and guaranteeRemaining == 0,
		},
	})
end

function RecoverySourceViewService.describeAll(poolRegistry: any, guaranteeState: any, accessTier: number)
	local sources = {}
	for _, pool in poolRegistry.ordered do
		local described = RecoverySourceViewService.describe(pool, guaranteeState, accessTier)
		if not described.ok then return described end
		table.insert(sources, described.value)
	end
	table.sort(sources, function(a, b) return a.baseCost < b.baseCost end)
	return Result.ok(sources)
end

return table.freeze(RecoverySourceViewService)
