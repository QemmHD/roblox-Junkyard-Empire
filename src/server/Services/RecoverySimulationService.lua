--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local RecoveryRarityTypes = require(Shared.Types.RecoveryRarityTypes)
local DeterministicRng = require(Shared.Util.DeterministicRng)
local ErrorCodes = require(Shared.Util.ErrorCodes)
local Result = require(Shared.Util.Result)
local ValueValidator = require(Shared.Validation.ValueValidator)
local WreckPoolValidator = require(Shared.Validation.WreckPoolValidator)
local RecoveryRollService = require(script.Parent.RecoveryRollService)
local SalvageGuaranteeService = require(script.Parent.SalvageGuaranteeService)

local RecoverySimulationService = {}

local function increment(counts: {[string]: number}, key: string)
	counts[key] = (counts[key] or 0) + 1
end

local function percentile(sorted: {number}, fraction: number): number
	local index = math.max(1, math.min(#sorted, math.ceil(#sorted * fraction)))
	return sorted[index]
end

function RecoverySimulationService.run(pool: any, registry: any, sampleCount: number, seedOffset: number?)
	local validation = WreckPoolValidator.validateAgainstRegistry(pool, registry)
	if not validation.ok then return validation end
	if not ValueValidator.isNonNegativeInteger(sampleCount) or sampleCount < pool.planning.minimumSimulationRecoveries
		or not ValueValidator.isNonNegativeInteger(seedOffset or 0) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.recovery_simulation.sample")
	end

	local guaranteeState = SalvageGuaranteeService.createState()
	local seedSequence = DeterministicRng.new(seedOffset or 0, "recovery_simulation_seed_sequence")
	local familyCounts = {}
	local trimCounts = {}
	local conditionBandCounts = {}
	local values = table.create(sampleCount)
	local sumFloat = 0
	local partSlots = 0
	local presentParts = 0
	local originalParts = 0
	local specialHistories = 0
	local rareResults = 0
	local jackpotResults = 0
	local immediateProfits = 0
	local immediateLosses = 0
	local quickSellProfits = 0
	local guaranteeActivations = 0
	local sumValue = 0
	local sumQuickSell = 0
	local sumRank = 0
	local sumRankSquared = 0
	local sumFloatSquared = 0
	local sumRankFloat = 0

	for index = 1, sampleCount do
		if index % 2_000 == 0 then task.wait() end
		local seed = seedSequence:nextRaw()
		local rolled = RecoveryRollService.rollValidated(pool, seed, registry, guaranteeState)
		if not rolled.ok then return rolled end
		local blueprint = rolled.value.blueprint
		guaranteeState = rolled.value.guaranteeStateAfter
		increment(familyCounts, blueprint.vehicleDefinition.definitionId)
		increment(trimCounts, blueprint.trim.trimDefinitionId)
		increment(conditionBandCounts, blueprint.conditionBandId)
		sumFloat += blueprint.overallFloat
		partSlots += blueprint.preliminaryValue.slotCount
		presentParts += blueprint.preliminaryValue.partCount
		originalParts += blueprint.preliminaryValue.originalPartCount
		if blueprint.history.historyDefinitionId ~= "history_ordinary" then specialHistories += 1 end
		local rank = RecoveryRarityTypes.rank(blueprint.resultRarityTier)
		if rank >= RecoveryRarityTypes.rank("Rare") then rareResults += 1 end
		if blueprint.preliminaryValue.estimatedValue >= pool.planning.jackpotValueThreshold then jackpotResults += 1 end
		if blueprint.preliminaryValue.estimatedValue > pool.baseCost then immediateProfits += 1 end
		if blueprint.preliminaryValue.estimatedValue < pool.baseCost then immediateLosses += 1 end
		if blueprint.preliminaryValue.quickSellValue > pool.baseCost then quickSellProfits += 1 end
		if blueprint.guaranteeDirective.activated then guaranteeActivations += 1 end
		values[index] = blueprint.preliminaryValue.estimatedValue
		sumValue += blueprint.preliminaryValue.estimatedValue
		sumQuickSell += blueprint.preliminaryValue.quickSellValue
		sumRank += rank
		sumRankSquared += rank * rank
		sumFloatSquared += blueprint.overallFloat * blueprint.overallFloat
		sumRankFloat += rank * blueprint.overallFloat
	end

	table.sort(values)
	local meanRank = sumRank / sampleCount
	local meanFloat = sumFloat / sampleCount
	local covariance = sumRankFloat / sampleCount - meanRank * meanFloat
	local rankVariance = sumRankSquared / sampleCount - meanRank * meanRank
	local floatVariance = sumFloatSquared / sampleCount - meanFloat * meanFloat
	local correlation = if rankVariance > 0 and floatVariance > 0 then covariance / math.sqrt(rankVariance * floatVariance) else 0
	return Result.ok({
		poolId = pool.poolId,
		poolVersion = pool.version,
		sampleCount = sampleCount,
		familyCounts = familyCounts,
		trimCounts = trimCounts,
		conditionBandCounts = conditionBandCounts,
		meanFloat = meanFloat,
		partCompleteness = presentParts / partSlots,
		originalPartRate = if presentParts > 0 then originalParts / presentParts else 0,
		specialHistoryRate = specialHistories / sampleCount,
		rareResultRate = rareResults / sampleCount,
		jackpotFrequency = jackpotResults / sampleCount,
		guaranteeActivationRate = guaranteeActivations / sampleCount,
		rarityFloatCorrelation = correlation,
		meanValue = sumValue / sampleCount,
		medianValue = percentile(values, 0.50),
		p10Value = percentile(values, 0.10),
		p90Value = percentile(values, 0.90),
		p99Value = percentile(values, 0.99),
		meanQuickSellValue = sumQuickSell / sampleCount,
		immediateProfitRate = immediateProfits / sampleCount,
		immediateLossRate = immediateLosses / sampleCount,
		quickSellProfitRate = quickSellProfits / sampleCount,
		finalGuaranteeState = guaranteeState,
	})
end

function RecoverySimulationService.validateGates(pool: any, metrics: any)
	if type(metrics) ~= "table" or metrics.sampleCount < pool.planning.minimumSimulationRecoveries then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.recovery_simulation.metrics")
	end
	local metricValues = {
		mean_float = metrics.meanFloat,
		part_completeness = metrics.partCompleteness,
		original_part_rate = metrics.originalPartRate,
		special_history_rate = metrics.specialHistoryRate,
		rare_result_rate = metrics.rareResultRate,
		mean_value = metrics.meanValue,
		immediate_profit_rate = metrics.immediateProfitRate,
		mean_quick_sell_value = metrics.meanQuickSellValue,
		quick_sell_profit_rate = metrics.quickSellProfitRate,
		guarantee_activation_rate = metrics.guaranteeActivationRate,
		rarity_float_correlation = metrics.rarityFloatCorrelation,
	}
	for metricId, expected in pool.planning.expectedRanges do
		local observed = metricValues[metricId]
		if not ValueValidator.isFiniteNumber(observed) or observed < expected.minimum or observed > expected.maximum then
			return Result.err(ErrorCodes.VALIDATION_FAILED, "error.recovery_simulation.gate_" .. metricId)
		end
	end
	return Result.ok(metrics)
end

return table.freeze(RecoverySimulationService)
