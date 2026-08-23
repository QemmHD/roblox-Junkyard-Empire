--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local WreckPoolRegistry = require(script.Parent.Parent.Definitions.WreckPoolRegistry)
local FloatGenerationService = require(script.Parent.Parent.Services.FloatGenerationService)
local RecoveryGenerationService = require(script.Parent.Parent.Services.RecoveryGenerationService)
local RecoveryRollService = require(script.Parent.Parent.Services.RecoveryRollService)
local RecoveryService = require(script.Parent.Parent.Services.RecoveryService)
local RecoverySimulationService = require(script.Parent.Parent.Services.RecoverySimulationService)
local SalvageGuaranteeService = require(script.Parent.Parent.Services.SalvageGuaranteeService)
local WeightedSelectionService = require(script.Parent.Parent.Services.WeightedSelectionService)

local BuildConfig = require(Shared.Config.BuildConfig)
local FeatureFlags = require(Shared.Config.FeatureFlags)
local ContentRegistry = require(Shared.Definitions.ContentRegistry)
local FloatConditionConfig = require(Shared.Config.FloatConditionConfig)
local RecoveryRarityTypes = require(Shared.Types.RecoveryRarityTypes)
local TransactionTypes = require(Shared.Types.TransactionTypes)
local ErrorCodes = require(Shared.Util.ErrorCodes)
local RecoveryResultValidator = require(Shared.Validation.RecoveryResultValidator)
local WreckPoolValidator = require(Shared.Validation.WreckPoolValidator)

local PhaseTwoWreckPoolTest = {}

local OPERATION_A = "op_a1111111-1111-4111-8111-111111111111"
local OPERATION_B = "op_b2222222-2222-4222-8222-222222222222"
local OPERATION_C = "op_c3333333-3333-4333-8333-333333333333"
local OPERATION_D = "op_d4444444-4444-4444-8444-444444444444"
local OPERATION_E = "op_e5555555-5555-4555-8555-555555555555"

local function copy(value: any): any
	if type(value) ~= "table" then return value end
	local result = {}
	for key, child in value do result[copy(key)] = copy(child) end
	return result
end

local function arrayContains(values: {string}, expected: string): boolean
	for _, value in values do if value == expected then return true end end
	return false
end

local function approximately(observed: number, expected: number, tolerance: number): boolean
	return math.abs(observed - expected) <= tolerance
end

local function operationRequest(operationId: string, poolId: string, userId: number?): any
	return {
		operationId = operationId,
		playerUserId = userId or 123,
		poolId = poolId,
	}
end

function PhaseTwoWreckPoolTest.run(): number
	local checks = 0
	local function check(condition: boolean, message: string)
		if not condition then error(message, 2) end
		checks += 1
	end

	-- Phase and platform locks.
	check(BuildConfig.Phase >= 2 and BuildConfig.Phase <= 3, "build must preserve Phase 2 probability contracts")
	check(
		BuildConfig.BuildVersion == "0.4.0-phase-2-wreck-pools"
			or BuildConfig.BuildVersion == "0.4.1-collector-discovery-foundation"
			or BuildConfig.BuildVersion == "0.4.2-provenance-ledger-foundation"
			or BuildConfig.BuildVersion == "0.4.3-atomic-custody-foundation"
			or BuildConfig.BuildVersion == "0.4.4-part-removal-foundation"
			or BuildConfig.BuildVersion == "0.5.0-phase-3-crane-vertical-slice"
			or BuildConfig.BuildVersion == "0.5.1-recovery-discovery-integration"
			or BuildConfig.BuildVersion == "0.5.2-recovery-discovery-part-removal"
			or BuildConfig.BuildVersion == "0.5.3-crane-recovery-loop-adapter",
		"Phase 2 build version must remain on an approved descendant build"
	)
	check(FeatureFlags.WreckProbabilityInfrastructure, "wreck probability infrastructure must be enabled")
	check((not FeatureFlags.Acquisition and not FeatureFlags.RemoteEndpoints) or (BuildConfig.Phase == 3 and FeatureFlags.CraneRecoveryVerticalSlice), "player-facing acquisition and remotes require the approved Phase 3 slice")
	check(not FeatureFlags.Persistence and not FeatureFlags.EconomyMutations and not FeatureFlags.Monetization, "persistence, live economy, and commerce must remain disabled")

	-- Three immutable, registry-backed starter pools.
	check(#WreckPoolRegistry.ordered == 3, "exactly three starter pools must be registered")
	check(WreckPoolRegistry.byId.municipal_tow_load ~= nil, "Municipal Tow Load must exist")
	check(WreckPoolRegistry.byId.insurance_recovery ~= nil, "Insurance Recovery must exist")
	check(WreckPoolRegistry.byId.collector_recovery ~= nil, "Collector Recovery must exist")
	local seenPoolIds = {}
	for _, pool in WreckPoolRegistry.ordered do
		check(WreckPoolValidator.validateAgainstRegistry(pool, ContentRegistry).ok, "registered pool must validate against content")
		check(table.isfrozen(pool) and table.isfrozen(pool.trimWeights), "pool definitions must be deeply immutable")
		check(not seenPoolIds[pool.poolId], "pool IDs must be unique")
		seenPoolIds[pool.poolId] = true
	end
	local municipal = WreckPoolRegistry.byId.municipal_tow_load
	local insurance = WreckPoolRegistry.byId.insurance_recovery
	local collector = WreckPoolRegistry.byId.collector_recovery
	check(municipal.baseCost < insurance.baseCost and insurance.baseCost < collector.baseCost, "starter costs must progress by source")
	check(municipal.missingPartProbability > insurance.missingPartProbability and insurance.missingPartProbability > collector.missingPartProbability, "source completeness personalities must differ")
	check(municipal.rarePartChance < insurance.rarePartChance and insurance.rarePartChance < collector.rarePartChance, "rare-component tendencies must differ")
	check(municipal.severeDamageProbability < insurance.severeDamageProbability, "insurance must retain a distinct severe-accident risk")
	check(municipal.originalityWeights[1].weight < collector.originalityWeights[1].weight, "collector source must favor original parts")

	-- Malformed pool definitions and references fail closed.
	local zeroWeight = copy(municipal)
	zeroWeight.vehicleFamilyWeights[1].weight = 0
	check(not WreckPoolValidator.validate(zeroWeight).ok, "zero family weight must fail")
	local negativeWeight = copy(municipal)
	negativeWeight.trimWeights[1].weight = -1
	check(not WreckPoolValidator.validate(negativeWeight).ok, "negative trim weight must fail")
	local duplicateEntry = copy(municipal)
	table.insert(duplicateEntry.trimWeights, copy(duplicateEntry.trimWeights[1]))
	check(not WreckPoolValidator.validate(duplicateEntry).ok, "duplicate weight entry IDs must fail")
	local missingVehicle = copy(municipal)
	missingVehicle.vehicleFamilyWeights[1].vehicleDefinitionId = "missing_vehicle_definition"
	check(WreckPoolValidator.validateAgainstRegistry(missingVehicle, ContentRegistry).code == ErrorCodes.NOT_FOUND, "missing vehicle reference must fail")
	local badProbability = copy(municipal)
	badProbability.missingPartProbability = 1.01
	check(not WreckPoolValidator.validate(badProbability).ok, "probabilities above one must fail")
	local badBounds = copy(municipal)
	badBounds.minimumRewardValue = badBounds.maximumRewardValue + 1
	check(not WreckPoolValidator.validate(badBounds).ok, "inverted reward constraints must fail")
	local badDistribution = copy(municipal)
	badDistribution.conditionDistribution.buckets[1].minimum = -0.01
	check(not WreckPoolValidator.validate(badDistribution).ok, "invalid float distribution must fail")
	local unreachableGuarantee = copy(municipal)
	unreachableGuarantee.guarantee.minimumRarityTier = "Historic"
	check(not WreckPoolValidator.validateAgainstRegistry(unreachableGuarantee, ContentRegistry).ok, "unreachable guarantee tier must fail")
	local mutatePool = pcall(function() municipal.baseCost = 1 end)
	check(not mutatePool, "committed pool configuration must reject mutation")

	-- Deterministic, stable, namespace-isolated weighted selection.
	local weightedEntries = {
		{ entryId = "alpha", weight = 70 },
		{ entryId = "beta", weight = 25 },
		{ entryId = "gamma", weight = 5 },
	}
	local firstSelection = WeightedSelectionService.select(weightedEntries, 44_221, "test_weight")
	local repeatedSelection = WeightedSelectionService.select(weightedEntries, 44_221, "test_weight")
	check(firstSelection.ok and repeatedSelection.ok and firstSelection.value.entryId == repeatedSelection.value.entryId, "same weighted seed must reproduce")
	local reorderedSelection = WeightedSelectionService.select({ weightedEntries[3], weightedEntries[1], weightedEntries[2] }, 44_221, "test_weight")
	check(reorderedSelection.ok and reorderedSelection.value.entryId == firstSelection.value.entryId, "input order must not change weighted outcome")
	local namespaceDifference = false
	for seed = 1, 100 do
		local one = WeightedSelectionService.select(weightedEntries, seed, "wreck_family")
		local two = WeightedSelectionService.select(weightedEntries, seed, "wreck_history")
		if one.value.entryId ~= two.value.entryId then namespaceDifference = true break end
	end
	check(namespaceDifference, "independent namespaces must produce distinct streams")
	check(not WeightedSelectionService.select({}, 1, "empty").ok, "empty weights must fail")
	check(not WeightedSelectionService.select({ { entryId = "bad", weight = 0 } }, 1, "zero").ok, "zero weight set must fail")
	check(not WeightedSelectionService.select({ { entryId = "bad", weight = -1 } }, 1, "negative").ok, "negative weight set must fail")
	local fractionalSelectionSafe = true
	for seed = 1, 1_000 do
		local selected = WeightedSelectionService.select({
			{ entryId = "fraction_a", weight = 0.1 },
			{ entryId = "fraction_b", weight = 0.2 },
			{ entryId = "fraction_c", weight = 0.7 },
		}, seed, "fractional_edge")
		if not selected.ok or selected.value == nil then fractionalSelectionSafe = false break end
	end
	check(fractionalSelectionSafe, "floating-point cumulative edges must always select a valid entry")
	local counts = { alpha = 0, beta = 0, gamma = 0 }
	for seed = 1, 100_000 do
		if seed % 10_000 == 0 then task.wait() end
		local selected = WeightedSelectionService.select(weightedEntries, seed, "distribution_fixture")
		counts[selected.value.entryId] += 1
	end
	check(approximately(counts.alpha / 100_000, 0.70, 0.01), "70% weighted outcome must meet tolerance")
	check(approximately(counts.beta / 100_000, 0.25, 0.01), "25% weighted outcome must meet tolerance")
	check(approximately(counts.gamma / 100_000, 0.05, 0.006), "5% weighted outcome must meet tolerance")

	-- Continuous float generation supports all planned curve families.
	local uniform = { kind = "Uniform", minimum = 0.2, maximum = 0.4 }
	local weightedBuckets = municipal.conditionDistribution
	local bimodal = collector.conditionDistribution
	local normalLike = insurance.conditionDistribution
	for index, distribution in { uniform, weightedBuckets, bimodal, normalLike } do
		local generatedA = FloatGenerationService.generate(distribution, 9_000 + index, "float_fixture")
		local generatedB = FloatGenerationService.generate(distribution, 9_000 + index, "float_fixture")
		check(generatedA.ok and generatedB.ok and generatedA.value == generatedB.value, "float curves must reproduce")
		check(generatedA.value >= 0 and generatedA.value <= 1, "generated float must stay normalized")
	end
	check(FloatGenerationService.classify(0.000001) == "exceptional", "lowest float band must classify")
	check(FloatGenerationService.classify(0.07) == "excellent", "band boundary must be half-open")
	check(FloatGenerationService.classify(0.15) == "used", "used boundary must classify")
	check(FloatGenerationService.classify(0.38) == "worn", "worn boundary must classify")
	check(FloatGenerationService.classify(0.45) == "salvage", "salvage boundary must classify")
	check(FloatConditionConfig.classify(1) == "salvage", "maximum float must classify")
	local engine = ContentRegistry.parts.ironclad_mule_engine_block_01
	local partFloatBounds = true
	for seed = 1, 2_000 do
		local generated = FloatGenerationService.generateForDefinition(collector.partFloatDistribution, seed, "part_bounds", engine.minFloat, engine.maxFloat)
		if not generated.ok or generated.value < engine.minFloat or generated.value > engine.maxFloat then partFloatBounds = false break end
	end
	check(partFloatBounds, "part floats must honor definition-specific bounds")
	check(not FloatGenerationService.generateForDefinition(uniform, 1, "bad_bounds", 0.8, 0.2).ok, "inverted part float bounds must fail")

	-- Guarantee state is explicit, pool-specific, deterministic, and auditable.
	local guaranteeState = SalvageGuaranteeService.createState()
	check(SalvageGuaranteeService.validateState(guaranteeState).ok, "new guarantee state must validate")
	local inactiveDirective = SalvageGuaranteeService.getDirective(municipal, guaranteeState)
	check(inactiveDirective.ok and not inactiveDirective.value.activated, "fresh guarantee must be inactive")
	guaranteeState.poolCounters.municipal_tow_load = {
		recoveriesSinceRare = municipal.guarantee.rareAfterRecoveries,
		recoveriesSinceHighValue = 0,
	}
	local activeDirective = SalvageGuaranteeService.getDirective(municipal, guaranteeState)
	check(activeDirective.ok and activeDirective.value.activated and activeDirective.value.minimumRarityTier == "Rare", "rare threshold must activate explicit tier floor")
	check(activeDirective.value.reasons[1] == "rare_threshold", "guarantee activation reason must be auditable")
	local resetState = SalvageGuaranteeService.update(municipal, guaranteeState, "Rare", municipal.guarantee.highValueThreshold)
	check(resetState.ok and resetState.value.poolCounters.municipal_tow_load.recoveriesSinceRare == 0, "Rare+ result must reset rare counter")
	check(resetState.value.poolCounters.municipal_tow_load.recoveriesSinceHighValue == 0, "high-value result must reset value counter")
	check(resetState.value.poolCounters.insurance_recovery == nil, "guarantee counters must remain pool-specific")
	local invalidGuaranteeState = copy(guaranteeState)
	invalidGuaranteeState.poolCounters.municipal_tow_load.recoveriesSinceRare = -1
	check(not SalvageGuaranteeService.validateState(invalidGuaranteeState).ok, "negative guarantee counters must fail")
	local highValuePool = copy(municipal)
	highValuePool.guarantee.highValueAfterRecoveries = 2
	local highValueState = SalvageGuaranteeService.createState()
	highValueState.poolCounters.municipal_tow_load = { recoveriesSinceRare = 0, recoveriesSinceHighValue = 2 }
	local highValueDirective = SalvageGuaranteeService.getDirective(highValuePool, highValueState)
	check(highValueDirective.ok and highValueDirective.value.minimumPreliminaryValue == municipal.guarantee.highValueThreshold, "high-value guarantee hook must activate explicitly")

	-- Full blueprint and record materialization remain deterministic and multidimensional.
	local directState = SalvageGuaranteeService.createState()
	local blueprintA = RecoveryRollService.rollBlueprint(municipal, 73_001, ContentRegistry, directState)
	local blueprintB = RecoveryRollService.rollBlueprint(municipal, 73_001, ContentRegistry, directState)
	check(blueprintA.ok and blueprintB.ok, "valid recovery blueprint must roll")
	check(RecoveryRollService.rollBlueprint(municipal, -1, ContentRegistry, directState).code == ErrorCodes.VALIDATION_FAILED, "negative recovery seed must fail closed")
	check(blueprintA.value.blueprint.vehicleDefinition.definitionId == blueprintB.value.blueprint.vehicleDefinition.definitionId, "family roll must reproduce")
	check(blueprintA.value.blueprint.trim.trimDefinitionId == blueprintB.value.blueprint.trim.trimDefinitionId, "trim roll must reproduce")
	check(blueprintA.value.blueprint.overallFloat == blueprintB.value.blueprint.overallFloat, "vehicle float must reproduce")
	check(blueprintA.value.blueprint.history.historyDefinitionId == blueprintB.value.blueprint.history.historyDefinitionId, "history must reproduce")
	check(blueprintA.value.blueprint.preliminaryValue.estimatedValue == blueprintB.value.blueprint.preliminaryValue.estimatedValue, "multidimensional preliminary value must reproduce")
	check(blueprintA.value.blueprint.resultRarityTier == RecoveryRarityTypes.maximum(blueprintA.value.blueprint.family.rarityTier, blueprintA.value.blueprint.trim.rarityTier), "vehicle rarity must exclude condition/history/component promotion")

	local generatedA = RecoveryGenerationService.generate(municipal, {
		operationId = OPERATION_A,
		playerUserId = 123,
		seed = 73_001,
		timestamp = 10_100,
		guaranteeState = directState,
	}, ContentRegistry)
	local generatedAgain = RecoveryGenerationService.generate(municipal, {
		operationId = OPERATION_A,
		playerUserId = 123,
		seed = 73_001,
		timestamp = 10_100,
		guaranteeState = directState,
	}, ContentRegistry)
	check(generatedA.ok and generatedAgain.ok, "full recovery must materialize")
	check(RecoveryResultValidator.validate(generatedA.value).ok, "canonical recovery result must validate")
	check(generatedA.value.vehicleRecord.uid == generatedAgain.value.vehicleRecord.uid, "same seed and pool version must reproduce unique record identity")
	check(generatedA.value.overallFloat == generatedAgain.value.overallFloat, "closing/reopening presentation cannot reroll result")
	check(generatedA.value.vehicleRecord.state == "InTransit" and generatedA.value.vehicleRecord.ownerUserId == 123, "committed future delivery must already be owned and in transit")
	check(generatedA.value.auditId == OPERATION_A and generatedA.value.vehicleRecord.acquisition.operationId == OPERATION_A, "audit identity must link recovery and vehicle")
	check(#generatedA.value.partRecords == #generatedA.value.partRecordIds, "all materialized part IDs must be canonical")
	local compatible = true
	local matchingIdentityValid = true
	for _, part in generatedA.value.partRecords do
		local definition = ContentRegistry.parts[part.definitionId]
		if not arrayContains(definition.compatibleVehicleDefinitionIds, generatedA.value.selectedVehicleDefinitionId)
			or not arrayContains(definition.compatibleSlotDefinitionIds, part.location.slotDefinitionId) then compatible = false end
		if part.matchingNumbers and (part.originalVehicleId ~= generatedA.value.vehicleRecord.uid or part.originalVehicleSerial ~= generatedA.value.vehicleRecord.vehicleSerial) then
			matchingIdentityValid = false
		end
	end
	check(compatible, "generated parts must be compatible with vehicle and slot")
	check(matchingIdentityValid, "matching-number parts must retain original vehicle identity")
	local immutableTop = pcall(function() generatedA.value.overallFloat = 0 end)
	local immutablePart = pcall(function() generatedA.value.partRecords[1].originalFloat = 0 end)
	check(not immutableTop and not immutablePart, "finalized recovery and nested collectible facts must be immutable")

	local missingFound = false
	local severeFound = false
	local variedRecord = nil
	for seed = 1, 250 do
		local rolled = RecoveryRollService.rollBlueprint(municipal, seed, ContentRegistry, SalvageGuaranteeService.createState())
		if rolled.value.blueprint.preliminaryValue.partCount < rolled.value.blueprint.preliminaryValue.slotCount then missingFound = true end
		if rolled.value.blueprint.severeDamage then severeFound = true end
		if rolled.value.blueprint.vehicleDefinition.definitionId == blueprintA.value.blueprint.vehicleDefinition.definitionId
			and (rolled.value.blueprint.overallFloat ~= blueprintA.value.blueprint.overallFloat or rolled.value.blueprint.mileage ~= blueprintA.value.blueprint.mileage) then
			variedRecord = rolled.value.blueprint
		end
		if missingFound and severeFound and variedRecord ~= nil then break end
	end
	check(missingFound, "configured wrecks must sometimes miss components")
	check(severeFound, "configured wrecks must sometimes suffer severe damage")
	check(variedRecord ~= nil, "duplicate families must retain independent condition/mileage identity")
	local rareTerrible = false
	local commonExcellent = false
	local commonRareComponent = false
	local rareMissingPowertrain = false
	for seed = 1, 2_000 do
		local rolled = RecoveryRollService.rollBlueprint(collector, seed, ContentRegistry, SalvageGuaranteeService.createState())
		local blueprint = rolled.value.blueprint
		if blueprint.resultRarityTier == "Rare" and blueprint.overallFloat > 0.70 then rareTerrible = true end
		if blueprint.resultRarityTier == "Common" and blueprint.overallFloat < 0.10 then commonExcellent = true end
		if blueprint.resultRarityTier == "Common" and blueprint.preliminaryValue.rarePartCount > 0 then commonRareComponent = true end
		if blueprint.resultRarityTier == "Rare" then
			for _, part in blueprint.partBlueprints do
				if part.slotDefinitionId == "engine_slot" and not part.exists then rareMissingPowertrain = true end
			end
		end
		if rareTerrible and commonExcellent and commonRareComponent and rareMissingPowertrain then break end
	end
	check(rareTerrible, "Rare configuration plus terrible condition must be possible")
	check(commonExcellent, "Common configuration plus exceptional condition must be possible")
	check(commonRareComponent, "Common vehicle plus rare component must be possible")
	check(rareMissingPowertrain, "Rare configuration plus missing engine must be possible")
	local generatedDifferent = RecoveryGenerationService.generate(municipal, {
		operationId = OPERATION_B,
		playerUserId = 123,
		seed = 73_002,
		timestamp = 10_101,
		guaranteeState = directState,
	}, ContentRegistry)
	check(generatedDifferent.ok and generatedDifferent.value.vehicleRecord.uid ~= generatedA.value.vehicleRecord.uid, "different recovery seed must produce a different VehicleRecord")
	local partIdentityDifferent = #generatedA.value.partRecords == 0 or #generatedDifferent.value.partRecords == 0
		or generatedA.value.partRecords[1].uid ~= generatedDifferent.value.partRecords[1].uid
	check(partIdentityDifferent, "duplicate-family components must remain unique PartRecords")

	-- Transaction boundary owns cost, replay, access, seed, and duplicate protection.
	local balances = { [123] = 20_000, [456] = 100, [789] = 20_000 }
	local access = { [123] = 3, [456] = 3, [789] = 1 }
	local seedCalls = 0
	local forcedSeed = 88_001
	local service = RecoveryService.new({
		poolRegistry = WreckPoolRegistry,
		contentRegistry = ContentRegistry,
		seedSource = function()
			seedCalls += 1
			return forcedSeed
		end,
		getBalance = function(userId) return balances[userId] or 0 end,
		setBalance = function(userId, _, amount) balances[userId] = amount end,
		getAccessTier = function(userId) return access[userId] or 0 end,
		clock = function() return 20_000 end,
	})
	local balanceBefore = balances[123]
	local recovered = service:recover(operationRequest(OPERATION_C, "municipal_tow_load"))
	check(recovered.ok and balances[123] == balanceBefore - municipal.baseCost, "authorized recovery must charge server cost exactly once")
	check(seedCalls == 1, "server seed source must resolve once")
	local replayed = service:recover(operationRequest(OPERATION_C, "municipal_tow_load"))
	check(replayed.ok and replayed.replayed and balances[123] == balanceBefore - municipal.baseCost, "transaction replay must not charge or reroll")
	check(seedCalls == 1 and replayed.value.vehicleRecord.uid == recovered.value.vehicleRecord.uid, "replay must return committed vehicle without another seed")
	check(service:getRecovery(OPERATION_C).value.vehicleRecord.uid == recovered.value.vehicleRecord.uid, "committed recovery must remain queryable")
	check(service:getTransaction(OPERATION_C).value.status == TransactionTypes.Statuses.Committed, "recovery transaction audit must commit")
	check(service:recover(operationRequest(OPERATION_C, "insurance_recovery")).code == ErrorCodes.CONFLICT, "operation ID reuse with changed pool must fail")
	check(service:recover(operationRequest(OPERATION_D, "missing_pool")).code == ErrorCodes.NOT_FOUND, "unknown recovery pool must fail")
	local priceInjection = operationRequest(OPERATION_D, "municipal_tow_load")
	priceInjection.price = 1
	check(service:recover(priceInjection).code == ErrorCodes.VALIDATION_FAILED, "client-style price injection must fail schema validation")
	check(service:recover({ poolId = "municipal_tow_load" }).code == ErrorCodes.VALIDATION_FAILED, "malformed recovery request must fail")
	check(service:recover(operationRequest(OPERATION_D, "municipal_tow_load", 456)).code == ErrorCodes.UNAUTHORIZED, "insufficient development cash must reject")
	check(balances[456] == 100, "rejected recovery must not charge")
	check(service:recover(operationRequest(OPERATION_E, "collector_recovery", 789)).code == ErrorCodes.UNAUTHORIZED, "locked access tier must reject")
	local duplicateBalance = balances[123]
	local duplicateSeed = service:recover(operationRequest(OPERATION_D, "municipal_tow_load"))
	check(duplicateSeed.code == ErrorCodes.CONFLICT, "different transaction may not duplicate exact vehicle identity")
	check(balances[123] == duplicateBalance, "duplicate prevention must run before charging")

	-- 100,000 full probability blueprints per starter pool with enforced gates.
	local metricsByPool = {}
	for poolIndex, pool in WreckPoolRegistry.ordered do
		local simulation = RecoverySimulationService.run(pool, ContentRegistry, 100_000, poolIndex * 1_000_000)
		check(simulation.ok, "large recovery simulation must complete")
		local gate = RecoverySimulationService.validateGates(pool, simulation.value)
		check(gate.ok, "configured statistical and economy gates must pass")
		check(simulation.value.sampleCount == 100_000, "simulation minimum must be enforced")
		check(simulation.value.p10Value <= simulation.value.medianValue and simulation.value.medianValue <= simulation.value.p90Value and simulation.value.p90Value <= simulation.value.p99Value, "value percentiles must be ordered")
		check(simulation.value.immediateProfitRate < 1 and simulation.value.immediateLossRate > 0, "recovery source must include both profit and loss outcomes")
		check(simulation.value.partCompleteness > 0 and simulation.value.partCompleteness < 1, "part completeness must remain probabilistic")
		check(simulation.value.originalPartRate > 0 and simulation.value.originalPartRate < 1, "originality must remain probabilistic")
		check(simulation.value.jackpotFrequency >= 0 and simulation.value.jackpotFrequency < 0.25, "jackpots must remain bounded")
		metricsByPool[pool.poolId] = simulation.value
		print(string.format(
			"[JunkyardEmpire][Phase2Simulation] pool=%s n=%d mean=%.2f median=%d p10=%d p90=%d p99=%d float=%.4f complete=%.4f original=%.4f rare=%.4f history=%.4f profit=%.4f loss=%.4f quickSellMean=%.2f quickSellProfit=%.4f jackpot=%.6f guarantee=%.6f rarityFloatCorr=%.5f",
			pool.poolId,
			simulation.value.sampleCount,
			simulation.value.meanValue,
			simulation.value.medianValue,
			simulation.value.p10Value,
			simulation.value.p90Value,
			simulation.value.p99Value,
			simulation.value.meanFloat,
			simulation.value.partCompleteness,
			simulation.value.originalPartRate,
			simulation.value.rareResultRate,
			simulation.value.specialHistoryRate,
			simulation.value.immediateProfitRate,
			simulation.value.immediateLossRate,
			simulation.value.meanQuickSellValue,
			simulation.value.quickSellProfitRate,
			simulation.value.jackpotFrequency,
			simulation.value.guaranteeActivationRate,
			simulation.value.rarityFloatCorrelation
		))
	end
	check(metricsByPool.municipal_tow_load.meanFloat > metricsByPool.insurance_recovery.meanFloat, "Municipal source must lean rougher than Insurance")
	check(metricsByPool.insurance_recovery.meanFloat > metricsByPool.collector_recovery.meanFloat, "Insurance source must lean rougher than Collector")
	check(metricsByPool.municipal_tow_load.partCompleteness < metricsByPool.insurance_recovery.partCompleteness, "Municipal source must be less complete than Insurance")
	check(metricsByPool.insurance_recovery.partCompleteness < metricsByPool.collector_recovery.partCompleteness, "Insurance source must be less complete than Collector")
	check(metricsByPool.municipal_tow_load.originalPartRate < metricsByPool.insurance_recovery.originalPartRate, "Municipal source must have fewer original parts than Insurance")
	check(metricsByPool.insurance_recovery.originalPartRate < metricsByPool.collector_recovery.originalPartRate, "Insurance source must have fewer original parts than Collector")
	check(math.abs(metricsByPool.municipal_tow_load.rarityFloatCorrelation) < 0.04, "Municipal rarity and condition must remain independent")
	check(math.abs(metricsByPool.insurance_recovery.rarityFloatCorrelation) < 0.04, "Insurance rarity and condition must remain independent")
	check(math.abs(metricsByPool.collector_recovery.rarityFloatCorrelation) < 0.04, "Collector rarity and condition must remain independent")

	return checks
end

return table.freeze(PhaseTwoWreckPoolTest)
