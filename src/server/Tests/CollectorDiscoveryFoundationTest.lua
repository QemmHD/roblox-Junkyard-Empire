--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local CollectorFloatConfig = require(Shared.Config.CollectorFloatConfig)
local InspectionConfig = require(Shared.Config.InspectionConfig)
local ContentRegistry = require(Shared.Definitions.ContentRegistry)
local ErrorCodes = require(Shared.Util.ErrorCodes)
local InspectionConfigValidator = require(Shared.Validation.InspectionConfigValidator)
local InspectionProgressValidator = require(Shared.Validation.InspectionProgressValidator)
local WreckPoolRegistry = require(script.Parent.Parent.Definitions.WreckPoolRegistry)
local CollectorFloatService = require(script.Parent.Parent.Services.CollectorFloatService)
local InspectionService = require(script.Parent.Parent.Services.InspectionService)
local PartInstanceService = require(script.Parent.Parent.Services.PartInstanceService)
local RecoveryGenerationService = require(script.Parent.Parent.Services.RecoveryGenerationService)
local SalvageGuaranteeService = require(script.Parent.Parent.Services.SalvageGuaranteeService)

local CollectorDiscoveryFoundationTest = {}

local OPERATION_A = "op_aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa"
local OPERATION_B = "op_bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb"

local function copy(value: any): any
	if type(value) ~= "table" then return value end
	local result = {}
	for key, child in value do result[copy(key)] = copy(child) end
	return result
end

local function countKeys(value: any): number
	local count = 0
	for _ in value do count += 1 end
	return count
end

local function contains(array: {any}, expected: any): boolean
	for _, value in array do if value == expected then return true end end
	return false
end

local function containsKey(value: any, expectedKey: string, seen: {[any]: boolean}?): boolean
	if type(value) ~= "table" then return false end
	local visited = seen or {}
	if visited[value] then return false end
	visited[value] = true
	for key, child in value do
		if key == expectedKey or containsKey(child, expectedKey, visited) then return true end
	end
	return false
end

local function approximately(first: number, second: number, tolerance: number): boolean
	return math.abs(first - second) <= tolerance
end

local function generatedRecovery(operationId: string, seed: number)
	return RecoveryGenerationService.generate(WreckPoolRegistry.byId.municipal_tow_load, {
		operationId = operationId,
		playerUserId = 123,
		seed = seed,
		timestamp = 40_000,
		guaranteeState = SalvageGuaranteeService.createState(),
	}, ContentRegistry)
end

function CollectorDiscoveryFoundationTest.run(): number
	local checks = 0
	local function check(condition: boolean, message: string)
		if not condition then error(message, 2) end
		checks += 1
	end

	-- The progression graph is data-driven, complete, acyclic, and strict.
	local configValidation = InspectionConfigValidator.validate(InspectionConfig)
	check(configValidation.ok, "canonical inspection configuration must validate")
	check(configValidation.value.factCount == 9 and configValidation.value.actionCount == 7, "inspection graph counts must remain explicit")
	check(CollectorFloatConfig.Version == 1 and #CollectorFloatConfig.EstimatedRarityBands == 5, "collector float heuristics must be versioned")
	local duplicateFact = copy(InspectionConfig)
	duplicateFact.Facts[2].factDefinitionId = duplicateFact.Facts[1].factDefinitionId
	check(not InspectionConfigValidator.validate(duplicateFact).ok, "duplicate facts must fail")
	local unknownFact = copy(InspectionConfig)
	unknownFact.Actions[1].revealFactDefinitionIds[1] = "unknown_fact"
	check(not InspectionConfigValidator.validate(unknownFact).ok, "unknown revealed facts must fail")
	local unknownAction = copy(InspectionConfig)
	unknownAction.Actions[2].requiredActionDefinitionIds[1] = "inspection_missing"
	check(not InspectionConfigValidator.validate(unknownAction).ok, "unknown action prerequisites must fail")
	local cyclic = copy(InspectionConfig)
	cyclic.Actions[1].requiredActionDefinitionIds[1] = "inspection_collector_measurement"
	check(not InspectionConfigValidator.validate(cyclic).ok, "cyclic or rootless inspection graphs must fail")
	local invalidTag = copy(InspectionConfig)
	invalidTag.NotablePartTagDefinitionIds.rare_factory_variant = false
	check(not InspectionConfigValidator.validate(invalidTag).ok, "disabled notable-tag entries must fail")

	-- Exact collector metrics preserve precision and use definition-relative position.
	local recovery = nil
	local recoverySeed = 0
	for seed = 1, 100 do
		local candidate = generatedRecovery(OPERATION_A, seed)
		if candidate.ok and #candidate.value.partRecords > 0 then
			recovery = candidate.value
			recoverySeed = seed
			break
		end
	end
	check(recovery ~= nil, "fixture recovery must contain at least one physical part")
	local engineDefinition = ContentRegistry.parts.ironclad_mule_engine_block_01
	local engineRecord = PartInstanceService.create(engineDefinition, {
		seed = 90_001,
		instanceKey = "engine_slot",
		timestamp = 40_001,
		ownerUserId = 123,
		originalFloat = 0.06004,
		mechanicalHealth = 0.27,
		configurationDefinitionId = recovery.selectedTrimDefinitionId,
		originalityType = "FactoryOriginal",
		matchingNumbers = true,
		originalVehicleId = recovery.vehicleRecord.uid,
		originalVehicleSerial = recovery.vehicleRecord.vehicleSerial,
		location = {
			state = "Installed",
			ownerUserId = 123,
			vehicleId = recovery.vehicleRecord.uid,
			slotDefinitionId = "engine_slot",
		},
	})
	check(engineRecord.ok, "precision fixture part must materialize")
	local metrics = CollectorFloatService.evaluate(engineRecord.value, engineDefinition)
	check(metrics.ok, "valid part collector metrics must evaluate")
	check(metrics.value.originalFloat == 0.06004, "collector metrics must preserve exact original float")
	check(metrics.value.distanceFromMinimum == 0.06004, "distance from theoretical minimum must remain exact")
	check(approximately(metrics.value.normalizedFloat, 0.06004 / 0.92, 1e-15), "normalized float must use definition bounds")
	check(approximately(metrics.value.floatPercentile, (0.06004 / 0.92) * 100, 1e-12), "float percentile must use the documented 0-100 scale")
	check(metrics.value.absoluteConditionBandId == "exceptional", "absolute condition band must remain separate")
	check(metrics.value.estimatedRarityBandId == "range_top_15_percent", "range-relative rarity heuristic must classify")
	local immutableMetrics = pcall(function() metrics.value.originalFloat = 0 end)
	check(not immutableMetrics, "collector metrics returned to callers must be immutable")
	local fixedDefinition = copy(engineDefinition)
	fixedDefinition.minFloat = 0.06004
	fixedDefinition.maxFloat = 0.06004
	local fixedMetrics = CollectorFloatService.evaluate(engineRecord.value, fixedDefinition)
	check(fixedMetrics.ok and fixedMetrics.value.normalizedFloat == 0 and fixedMetrics.value.floatPercentile == 0, "fixed-range definitions must avoid division by zero")
	check(fixedMetrics.value.estimatedRarityBandId == "range_top_0_1_percent", "fixed-range definitions must resolve to their minimum position")
	check(not CollectorFloatService.evaluate(engineRecord.value, ContentRegistry.parts.ironclad_mule_transmission_01).ok, "definition identity mismatch must fail")
	local alteredFloat = copy(engineRecord.value)
	alteredFloat.originalFloat = 0.99
	check(not CollectorFloatService.evaluate(alteredFloat, engineDefinition).ok, "out-of-definition float must fail")
	check(engineRecord.value.originalFloat == 0.06004, "metric evaluation must not mutate the item record")

	-- The server registers an authoritative recovery and enforces ownership.
	local now = 50_000
	local service = InspectionService.new({
		contentRegistry = ContentRegistry,
		clock = function() return now end,
	})
	local registered = service:registerRecovery(recovery)
	check(registered.ok and registered.value.vehicleId == recovery.vehicleRecord.uid, "authoritative recovery must register")
	local registerReplay = service:registerRecovery(recovery)
	check(registerReplay.ok and registerReplay.replayed, "identical recovery registration must replay safely")
	local conflictingRecovery = generatedRecovery(OPERATION_B, recoverySeed)
	check(conflictingRecovery.ok and conflictingRecovery.value.vehicleRecord.uid == recovery.vehicleRecord.uid, "conflict fixture must reuse deterministic vehicle identity")
	check(service:registerRecovery(conflictingRecovery.value).code == ErrorCodes.CONFLICT, "same vehicle identity with a different audit must conflict")
	check(service:beginInspection(456, recovery.vehicleRecord.uid).code == ErrorCodes.UNAUTHORIZED, "non-owner inspection must fail")
	check(service:beginInspection(0, recovery.vehicleRecord.uid).code == ErrorCodes.VALIDATION_FAILED, "invalid actor must fail")
	check(service:performAction(123, recovery.vehicleRecord.uid, "inspection_walkaround").code == ErrorCodes.INVALID_STATE, "actions before begin must fail")

	-- Initial projections contain no generated secrets and expose only valid next actions.
	local begun = service:beginInspection(123, recovery.vehicleRecord.uid)
	check(begun.ok and begun.value.progress.revision == 0, "owner must begin inspection at revision zero")
	check(InspectionProgressValidator.validateAgainstConfig(begun.value.progress, InspectionConfig).ok, "initial progress must validate")
	check(countKeys(begun.value.view.known) == 0, "initial projection must reveal no facts")
	check(#begun.value.view.unknownFactDefinitionIds == #InspectionConfig.Facts, "initial projection must enumerate unknown areas")
	check(#begun.value.view.availableActionDefinitionIds == 1 and begun.value.view.availableActionDefinitionIds[1] == "inspection_walkaround", "only walkaround may begin the graph")
	check(not containsKey(begun.value.view, "generationSeed") and not containsKey(begun.value.view, "guarantee"), "initial projection must omit server generation metadata")
	local immutableView = pcall(function() begun.value.view.known.injected = true end)
	check(not immutableView, "client-safe projection must be recursively immutable")
	local beginReplay = service:beginInspection(123, recovery.vehicleRecord.uid)
	check(beginReplay.ok and beginReplay.replayed and beginReplay.value.progress.revision == 0, "begin retry must not advance progress")
	check(service:performAction(123, recovery.vehicleRecord.uid, "inspection_odometer_check").code == ErrorCodes.INVALID_STATE, "prerequisites must be enforced")
	check(service:performAction(123, recovery.vehicleRecord.uid, "inspection_unknown_action").code == ErrorCodes.NOT_FOUND, "unknown semantic actions must fail")

	-- Facts become visible only after their server-approved action.
	now += 1
	local walkaround = service:performAction(123, recovery.vehicleRecord.uid, "inspection_walkaround")
	check(walkaround.ok and walkaround.value.progress.revision == 1, "walkaround must advance once")
	check(walkaround.value.view.known.vehicleIdentity.vehicleDefinitionId == recovery.selectedVehicleDefinitionId, "walkaround must reveal vehicle identity")
	check(walkaround.value.view.known.basicCondition.conditionBandId == recovery.conditionBandId, "walkaround must reveal only basic condition")
	check(walkaround.value.view.known.mileage == nil and walkaround.value.view.known.components == nil, "walkaround must not reveal deeper facts")
	check(not containsKey(walkaround.value.view, "overallFloat") and not containsKey(walkaround.value.view, "mechanicalHealth"), "basic view must hide exact condition values")
	local repeatedWalkaround = service:performAction(123, recovery.vehicleRecord.uid, "inspection_walkaround")
	check(repeatedWalkaround.ok and repeatedWalkaround.replayed and repeatedWalkaround.value.progress.revision == 1, "action retry must be idempotent")

	now += 1
	local odometer = service:performAction(123, recovery.vehicleRecord.uid, "inspection_odometer_check")
	check(odometer.ok and odometer.value.view.known.mileage == recovery.vehicleRecord.mileage, "odometer action must reveal exact mileage")
	now += 1
	local sourceResearch = service:performAction(123, recovery.vehicleRecord.uid, "inspection_source_research")
	check(sourceResearch.ok and sourceResearch.value.view.known.sourceHistory.historyDefinitionId == recovery.history.historyDefinitionId, "source research must reveal generated history")
	check(contains(sourceResearch.value.view.known.sourceHistory.tagDefinitionIds, "source_" .. recovery.poolId), "source research must reveal approved provenance tags")
	now += 1
	local market = service:performAction(123, recovery.vehicleRecord.uid, "inspection_market_reference")
	check(market.ok and market.value.view.known.estimatedValue.minimum == recovery.vehicleRecord.valuation.estimatedMinimum, "market reference must reveal estimated minimum")
	check(market.value.view.known.estimatedValue.maximum == recovery.vehicleRecord.valuation.estimatedMaximum, "market reference must reveal estimated maximum")
	check(not containsKey(market.value.view, "quickSellValue") and not containsKey(market.value.view, "recoveryCost"), "market projection must not leak settlement values")

	now += 1
	local survey = service:performAction(123, recovery.vehicleRecord.uid, "inspection_component_survey")
	check(survey.ok and #survey.value.view.known.components == #ContentRegistry.vehicles[recovery.selectedVehicleDefinitionId].partSlots, "component survey must include every physical slot")
	local presentComponent = nil
	for _, component in survey.value.view.known.components do
		if component.present then presentComponent = component break end
	end
	check(presentComponent ~= nil, "component fixture must include a present part")
	check(presentComponent.mechanicalHealth ~= nil, "component survey must reveal mechanical health")
	check(presentComponent.origin == nil and presentComponent.collectorIdentity == nil, "component survey must hide origin and float")
	check(not containsKey(survey.value.view, "originalFloat") and not containsKey(survey.value.view, "matchingNumbers"), "component survey must not leak collector identity")

	local expectedPart = nil
	for _, partRecord in recovery.partRecords do
		if partRecord.location.slotDefinitionId == presentComponent.slotDefinitionId then expectedPart = partRecord break end
	end
	check(expectedPart ~= nil, "visible component must link to an authoritative part")
	now += 1
	local serial = service:performAction(123, recovery.vehicleRecord.uid, "inspection_serial_verification")
	local serialComponent = nil
	for _, component in serial.value.view.known.components do
		if component.slotDefinitionId == presentComponent.slotDefinitionId then serialComponent = component break end
	end
	check(serial.ok and serialComponent.origin.originalityType == expectedPart.originalityType, "serial verification must reveal server originality")
	check(serialComponent.origin.matchingNumbers == expectedPart.matchingNumbers, "serial verification must reveal server matching result")
	check(serialComponent.collectorIdentity == nil and not containsKey(serial.value.view, "originalFloat"), "serial verification must still hide float")

	now += 1
	local collector = service:performAction(123, recovery.vehicleRecord.uid, "inspection_collector_measurement")
	local collectorComponent = nil
	for _, component in collector.value.view.known.components do
		if component.slotDefinitionId == presentComponent.slotDefinitionId then collectorComponent = component break end
	end
	check(collector.ok and collector.value.progress.revision == #InspectionConfig.Actions, "complete inspection must advance once per action")
	check(collectorComponent.collectorIdentity.originalFloat == expectedPart.originalFloat, "collector measurement must reveal exact immutable float")
	check(collectorComponent.collectorIdentity.metrics.originalFloat == expectedPart.originalFloat, "collector metrics must retain the authoritative float")
	check(type(collectorComponent.collectorIdentity.notableTraitDefinitionIds) == "table", "collector measurement must return filtered notable traits")
	check(#collector.value.view.unknownFactDefinitionIds == 0 and #collector.value.view.availableActionDefinitionIds == 0, "complete graph must leave no unknown facts or actions")
	check(InspectionProgressValidator.validateAgainstConfig(collector.value.progress, InspectionConfig).ok, "completed progress must validate")
	check(not containsKey(collector.value.view, "generationSeed") and not containsKey(collector.value.view, "guarantee"), "complete projection must still omit server RNG and guarantee state")
	check(service:getView(456, recovery.vehicleRecord.uid).code == ErrorCodes.UNAUTHORIZED, "non-owner view access must fail")
	local currentView = service:getView(123, recovery.vehicleRecord.uid)
	check(currentView.ok and currentView.value.progress.revision == #InspectionConfig.Actions, "owner must retrieve current projection")

	-- Impossible progress and lifecycle cleanup fail closed.
	local injectedProgress = copy(collector.value.progress)
	injectedProgress.revealedFactDefinitionIds.injected_secret = true
	check(not InspectionProgressValidator.validateAgainstConfig(injectedProgress, InspectionConfig).ok, "unearned facts must fail")
	local revisionMismatch = copy(collector.value.progress)
	revisionMismatch.revision += 1
	check(not InspectionProgressValidator.validate(revisionMismatch).ok, "revision must equal completed action count")
	check(service:removeRecovery(recovery.vehicleRecord.uid, OPERATION_B).code == ErrorCodes.CONFLICT, "wrong recovery audit must not remove state")
	check(service:clearPlayer(123).ok, "player inspection state must clean up")
	check(service:getView(123, recovery.vehicleRecord.uid).code == ErrorCodes.NOT_FOUND, "cleared player progress must be unavailable")
	check(service:beginInspection(123, recovery.vehicleRecord.uid).ok, "registered recovery may be inspected again after session cleanup")
	check(service:removeRecovery(recovery.vehicleRecord.uid, OPERATION_A).ok, "server may remove the exact registered recovery")
	check(service:getView(123, recovery.vehicleRecord.uid).code == ErrorCodes.NOT_FOUND, "removed recovery and progress must be unavailable")
	check(recovery.vehicleRecord.uid == registered.value.vehicleId and recovery.partRecords[1].originalFloat ~= nil, "inspection must never mutate the frozen recovery result")

	return checks
end

return table.freeze(CollectorDiscoveryFoundationTest)
