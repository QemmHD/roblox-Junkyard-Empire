--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local BuildConfig = require(Shared.Config.BuildConfig)
local FeatureFlags = require(Shared.Config.FeatureFlags)
local ContentRegistry = require(Shared.Definitions.ContentRegistry)
local ErrorCodes = require(Shared.Util.ErrorCodes)
local Id = require(Shared.Util.Id)
local Result = require(Shared.Util.Result)
local RecoveryDiscoveryReceiptValidator = require(Shared.Validation.RecoveryDiscoveryReceiptValidator)
local RecoveryResultValidator = require(Shared.Validation.RecoveryResultValidator)
local WreckPoolRegistry = require(script.Parent.Parent.Definitions.WreckPoolRegistry)
local InspectionService = require(script.Parent.Parent.Services.InspectionService)
local PartInstanceService = require(script.Parent.Parent.Services.PartInstanceService)
local ProvenanceLedgerService = require(script.Parent.Parent.Services.ProvenanceLedgerService)
local RecoveryDiscoveryIntegrationService = require(script.Parent.Parent.Services.RecoveryDiscoveryIntegrationService)
local RecoveryGenerationService = require(script.Parent.Parent.Services.RecoveryGenerationService)
local RecoveryService = require(script.Parent.Parent.Services.RecoveryService)
local SalvageGuaranteeService = require(script.Parent.Parent.Services.SalvageGuaranteeService)

local RecoveryDiscoveryIntegrationTest = {}

local OPERATION_A = "op_20000000-0000-4000-8000-000000000001"
local OPERATION_B = "op_20000000-0000-4000-8000-000000000002"
local OPERATION_C = "op_20000000-0000-4000-8000-000000000003"

local function copy(value: any): any
	if type(value) ~= "table" then return value end
	local result = {}
	for key, child in value do result[copy(key)] = copy(child) end
	return result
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

local function generatedRecovery(operationId: string, seed: number, playerUserId: number?): any
	local generated = RecoveryGenerationService.generate(WreckPoolRegistry.byId.municipal_tow_load, {
		operationId = operationId,
		playerUserId = playerUserId or 123,
		seed = seed,
		timestamp = 90_000,
		guaranteeState = SalvageGuaranteeService.createState(),
	}, ContentRegistry)
	assert(generated.ok, "integration recovery fixture must generate")
	return generated.value
end

local function harness(seed: number, preparedHook: ((any) -> any)?): any
	local balance = 20_000
	local seedCalls = 0
	local now = 91_000
	local inspection = InspectionService.new({
		contentRegistry = ContentRegistry,
		clock = function() return now end,
	})
	local ledger = ProvenanceLedgerService.new({ clock = function() return now end })
	local integration = RecoveryDiscoveryIntegrationService.new({
		inspectionService = inspection,
		provenanceLedgerService = ledger,
	})
	local hook = preparedHook or function(recovery: any)
		return integration:registerCommittedRecovery(recovery)
	end
	local recoveryService = RecoveryService.new({
		poolRegistry = WreckPoolRegistry,
		contentRegistry = ContentRegistry,
		seedSource = function()
			seedCalls += 1
			return seed
		end,
		getBalance = function(_playerUserId: number, _currencyDefinitionId: string) return balance end,
		setBalance = function(_playerUserId: number, _currencyDefinitionId: string, amount: number) balance = amount end,
		getAccessTier = function(_playerUserId: number) return 3 end,
		clock = function() return now end,
		onRecoveryPrepared = hook,
	})
	return {
		recoveryService = recoveryService,
		integration = integration,
		inspection = inspection,
		ledger = ledger,
		balance = function() return balance end,
		seedCalls = function() return seedCalls end,
		advanceClock = function() now += 1 end,
	}
end

function RecoveryDiscoveryIntegrationTest.run(): number
	local checks = 0
	local function check(condition: boolean, message: string)
		if not condition then error(message, 2) end
		checks += 1
	end

	check(BuildConfig.BuildVersion == "0.5.1-recovery-discovery-integration"
		or BuildConfig.BuildVersion == "0.5.2-recovery-discovery-part-removal"
		or BuildConfig.BuildVersion == "0.5.3-crane-recovery-loop-adapter", "recovery-discovery integration build must remain on an approved descendant")
	check(BuildConfig.FeatureFlagVersion >= 7 and FeatureFlags.RecoveryDiscoveryIntegrationInfrastructure, "integration infrastructure must remain versioned and enabled")
	check((not FeatureFlags.RemoteEndpoints and not FeatureFlags.Acquisition)
		or (BuildConfig.Phase == 3 and FeatureFlags.CraneRecoveryVerticalSlice and FeatureFlags.RemoteEndpoints and FeatureFlags.Acquisition), "integration may coexist only with the reviewed Phase 3 intent boundary")
	check(not FeatureFlags.Inspection, "integration must not expose collector inspection remotely")
	check(not FeatureFlags.Persistence and not FeatureFlags.EconomyMutations and not FeatureFlags.Monetization, "integration must remain memory-only and commerce-free")

	-- Only server intent enters RecoveryService; generated facts are never accepted in the request.
	local secured = harness(47, nil)
	local baseBalance = secured.balance()
	local injectedFloat = {
		operationId = OPERATION_A,
		playerUserId = 123,
		poolId = "municipal_tow_load",
		originalFloat = 0.00001,
	}
	check(secured.recoveryService:recover(injectedFloat).code == ErrorCodes.VALIDATION_FAILED, "client float injection must fail")
	local injectedMatching = {
		operationId = OPERATION_A,
		playerUserId = 123,
		poolId = "municipal_tow_load",
		matchingNumbers = true,
	}
	check(secured.recoveryService:recover(injectedMatching).code == ErrorCodes.VALIDATION_FAILED, "client matching-numbers injection must fail")
	local injectedOwner = {
		operationId = OPERATION_A,
		playerUserId = 123,
		poolId = "municipal_tow_load",
		ownerUserId = 999,
	}
	check(secured.recoveryService:recover(injectedOwner).code == ErrorCodes.VALIDATION_FAILED, "client ownership injection must fail")
	check(secured.recoveryService:recover({ operationId = OPERATION_A, playerUserId = 0 / 0, poolId = "municipal_tow_load" }).code == ErrorCodes.VALIDATION_FAILED, "NaN actor input must fail")
	check(secured.recoveryService:recover({ operationId = OPERATION_A, playerUserId = math.huge, poolId = "municipal_tow_load" }).code == ErrorCodes.VALIDATION_FAILED, "infinite actor input must fail")
	check(secured.seedCalls() == 0 and secured.balance() == baseBalance, "malformed requests must not roll or charge")

	-- A committed crane recovery registers the exact unique vehicle, parts, and genesis lineage once.
	local committed = secured.recoveryService:recover({
		operationId = OPERATION_A,
		playerUserId = 123,
		poolId = "municipal_tow_load",
	})
	check(committed.ok and RecoveryResultValidator.validate(committed.value).ok, "authoritative recovery must commit and validate")
	local recovery = committed.value
	local receiptResult = secured.integration:getRegistration(OPERATION_A)
	check(receiptResult.ok and RecoveryDiscoveryReceiptValidator.validate(receiptResult.value).ok, "committed recovery must produce a valid integration receipt")
	local receipt = receiptResult.value
	check(receipt.recoveryId == recovery.auditId and receipt.transactionId == recovery.transactionId, "receipt must preserve recovery and transaction identity")
	check(receipt.vehicleInstanceId == recovery.vehicleRecord.uid and receipt.vehicleDefinitionId == recovery.vehicleRecord.definitionId, "receipt must identify the exact generated vehicle")
	check(receipt.ownerUserId == 123 and receipt.sourcePoolId == recovery.poolId, "receipt ownership and source must be server-derived")
	check(receipt.generatedAt == recovery.createdAt and receipt.structuralCondition == recovery.vehicleRecord.condition.structural, "receipt must preserve generation and structural condition")
	check(receipt.partInstanceCount == #recovery.partRecords and receipt.provenanceEventCount == #recovery.provenanceEvents, "receipt must account for every unique entity and genesis event")
	check(Id.isUniqueId(receipt.vehicleInstanceId, "veh"), "vehicle instance identity must use the authoritative namespace")
	check(table.isfrozen(receipt) and table.isfrozen(receipt.installedPartInstanceIds), "integration receipt must be recursively immutable")
	local receiptMutation = pcall(function() receipt.ownerUserId = 999 end)
	check(not receiptMutation, "callers cannot mutate the registered owner")

	local seenPartIds = {}
	for _, partRecord in recovery.partRecords do
		local partDefinition = ContentRegistry.parts[partRecord.definitionId]
		check(Id.isUniqueId(partRecord.uid, "part") and not seenPartIds[partRecord.uid], "every generated part identity must be unique")
		seenPartIds[partRecord.uid] = true
		check(receipt.installedPartInstanceIds[partRecord.location.slotDefinitionId] == partRecord.uid, "receipt installation map must preserve exact part relationships")
		check(partRecord.location.vehicleId == receipt.vehicleInstanceId and partRecord.location.ownerUserId == receipt.ownerUserId, "installed part must share vehicle custody")
		check(partRecord.originalFloat >= partDefinition.minFloat and partRecord.originalFloat <= partDefinition.maxFloat, "part float must remain within definition bounds")
		check(partRecord.discovery.discoveredAt == nil and partRecord.discovery.originalDiscovererUserId == nil, "new parts must begin undiscovered")
	end
	check(secured.balance() == baseBalance - WreckPoolRegistry.byId.municipal_tow_load.baseCost, "successful recovery must charge the configured server cost once")
	check(secured.seedCalls() == 1, "successful recovery must consume one server seed")

	local vehicleHistory = secured.ledger:getHistory("Vehicle", recovery.vehicleRecord.uid)
	check(vehicleHistory.ok and #vehicleHistory.value == 1 and vehicleHistory.value[1].operationId == OPERATION_A, "vehicle genesis lineage must register")
	for _, partRecord in recovery.partRecords do
		local partHistory = secured.ledger:getHistory("Part", partRecord.uid)
		check(partHistory.ok and #partHistory.value == 1, "every installed part genesis lineage must register")
		check(partHistory.value[1].context.relatedVehicleId == recovery.vehicleRecord.uid, "part provenance must retain its original vehicle")
	end

	local replay = secured.recoveryService:recover({
		operationId = OPERATION_A,
		playerUserId = 123,
		poolId = "municipal_tow_load",
	})
	check(replay.ok and replay.replayed and replay.value.vehicleRecord.uid == recovery.vehicleRecord.uid, "recovery replay must return the exact committed wreck")
	check(secured.seedCalls() == 1 and secured.balance() == baseBalance - WreckPoolRegistry.byId.municipal_tow_load.baseCost, "replay must not reroll or recharge")
	local integrationReplay = secured.integration:registerCommittedRecovery(recovery)
	check(integrationReplay.ok and integrationReplay.replayed, "direct integration retry must be idempotent")
	check(#secured.ledger:getHistory("Vehicle", recovery.vehicleRecord.uid).value == 1, "integration replay must not duplicate provenance")

	-- Inspection starts empty and progressively reveals only server-approved facts.
	check(secured.integration:beginInspection(456, receipt.vehicleInstanceId).code == ErrorCodes.UNAUTHORIZED, "non-owner inspection must fail")
	local begun = secured.integration:beginInspection(123, receipt.vehicleInstanceId)
	check(begun.ok and next(begun.value.view.known) == nil, "initial inspection must reveal no generated facts")
	check(not containsKey(begun.value.view, "originalFloat") and not containsKey(begun.value.view, "matchingNumbers"), "initial projection must hide collectible facts")
	check(not containsKey(begun.value.view, "generationSeed") and not containsKey(begun.value.view, "guarantee"), "client projection must hide generation metadata")
	check(secured.integration:performInspectionAction(123, receipt.vehicleInstanceId, "inspection_serial_verification").code == ErrorCodes.INVALID_STATE, "inspection prerequisites must be enforced")

	secured.advanceClock()
	local walkaround = secured.integration:performInspectionAction(123, receipt.vehicleInstanceId, "inspection_walkaround")
	check(walkaround.ok and walkaround.value.view.known.vehicleIdentity.vehicleDefinitionId == receipt.vehicleDefinitionId, "walkaround must reveal the authoritative vehicle identity")
	check(walkaround.value.view.known.basicCondition.conditionBandId == recovery.conditionBandId, "walkaround must reveal only the basic condition band")
	check(walkaround.value.view.known.components == nil and not containsKey(walkaround.value.view, "originalFloat"), "walkaround must keep components and floats hidden")
	local walkaroundReplay = secured.integration:performInspectionAction(123, receipt.vehicleInstanceId, "inspection_walkaround")
	check(walkaroundReplay.ok and walkaroundReplay.replayed and walkaroundReplay.value.progress.revision == 1, "inspection action replay must not advance twice")

	secured.advanceClock()
	local survey = secured.integration:performInspectionAction(123, receipt.vehicleInstanceId, "inspection_component_survey")
	check(survey.ok and survey.value.view.known.components ~= nil, "component survey must reveal the installed component inventory")
	local surveyedComponent = nil
	for _, component in survey.value.view.known.components do
		if component.present then surveyedComponent = component break end
	end
	check(surveyedComponent ~= nil and Id.isUniqueId(surveyedComponent.itemInstanceId, "part"), "component survey must reveal a real unique part identity")
	check(surveyedComponent.mechanicalHealth ~= nil and surveyedComponent.origin == nil and surveyedComponent.collectorIdentity == nil, "survey must reveal mechanical health but not origin or float")
	check(not containsKey(survey.value.view, "matchingNumbers") and not containsKey(survey.value.view, "originalFloat"), "survey projection must omit unrevealed collectible facts")

	local exactPart = nil
	for _, partRecord in recovery.partRecords do
		if partRecord.uid == surveyedComponent.itemInstanceId then exactPart = partRecord break end
	end
	check(exactPart ~= nil, "revealed component identity must map to the exact generated part")
	secured.advanceClock()
	local serial = secured.integration:performInspectionAction(123, receipt.vehicleInstanceId, "inspection_serial_verification")
	local serialComponent = nil
	for _, component in serial.value.view.known.components do
		if component.itemInstanceId == exactPart.uid then serialComponent = component break end
	end
	check(serial.ok and serialComponent.origin.originalityType == exactPart.originalityType, "serial inspection must reveal server-generated originality")
	check(serialComponent.origin.matchingNumbers == exactPart.matchingNumbers, "serial inspection must reveal the authoritative matching-numbers result")
	check(serialComponent.collectorIdentity == nil and not containsKey(serial.value.view, "originalFloat"), "serial inspection must still hide float")

	secured.advanceClock()
	local collector = secured.integration:performInspectionAction(123, receipt.vehicleInstanceId, "inspection_collector_measurement")
	local collectorComponent = nil
	for _, component in collector.value.view.known.components do
		if component.itemInstanceId == exactPart.uid then collectorComponent = component break end
	end
	local exactDefinition = ContentRegistry.parts[exactPart.definitionId]
	check(collector.ok and collectorComponent.collectorIdentity.originalFloat == exactPart.originalFloat, "collector inspection must reveal the exact permanent float")
	check(collectorComponent.collectorIdentity.metrics.definitionMinimum == exactDefinition.minFloat, "collector projection must expose the applicable minimum only after measurement")
	check(collectorComponent.collectorIdentity.metrics.definitionMaximum == exactDefinition.maxFloat, "collector projection must expose the applicable maximum only after measurement")
	check(collectorComponent.collectorIdentity.metrics.originalFloat == exactPart.originalFloat, "collector significance must calculate from the authoritative specimen")
	check(table.isfrozen(collector.value.view) and table.isfrozen(collectorComponent.collectorIdentity), "client discovery projection must be immutable")

	-- Mechanical repair may change health, but it can never change collector identity.
	local repairedPart = copy(exactPart)
	repairedPart.mechanicalHealth = 1
	repairedPart.updatedAt += 1
	check(PartInstanceService.validateMutation(exactPart, repairedPart, exactDefinition).ok, "mechanical health may be repaired independently")
	check(repairedPart.originalFloat == exactPart.originalFloat, "repair must preserve OriginalFloat exactly")
	local forgedFloat = copy(repairedPart)
	forgedFloat.originalFloat = (exactDefinition.minFloat + exactDefinition.maxFloat) / 2
	if forgedFloat.originalFloat == exactPart.originalFloat then
		forgedFloat.originalFloat = (exactDefinition.minFloat * 2 + exactDefinition.maxFloat) / 3
	end
	check(forgedFloat.originalFloat >= exactDefinition.minFloat
		and forgedFloat.originalFloat <= exactDefinition.maxFloat
		and forgedFloat.originalFloat ~= exactPart.originalFloat, "float-mutation fixture must remain valid within definition bounds")
	check(not PartInstanceService.validateMutation(exactPart, forgedFloat, exactDefinition).ok, "OriginalFloat mutation must fail even after repair")
	local matchingEligiblePart = nil
	for _, partRecord in recovery.partRecords do
		if ContentRegistry.parts[partRecord.definitionId].matchingNumbersEligible then
			matchingEligiblePart = partRecord
			break
		end
	end
	check(matchingEligiblePart ~= nil, "integration fixture must include a matching-number-eligible component")
	local matchingEligibleDefinition = ContentRegistry.parts[matchingEligiblePart.definitionId]
	local forgedMatching = copy(matchingEligiblePart)
	forgedMatching.matchingNumbers = not matchingEligiblePart.matchingNumbers
	check(not PartInstanceService.validateMutation(matchingEligiblePart, forgedMatching, matchingEligibleDefinition).ok, "matching-numbers identity must remain immutable")

	-- Validators reject duplicate identities, non-finite facts, and conflicting replays.
	local duplicatePart = copy(recovery)
	if #duplicatePart.partRecords >= 2 then
		duplicatePart.partRecords[2].uid = duplicatePart.partRecords[1].uid
		duplicatePart.partRecordIds[2] = duplicatePart.partRecords[1].uid
	end
	check(not RecoveryResultValidator.validate(duplicatePart).ok, "duplicate ItemInstanceId must fail")
	local nanFloat = copy(recovery)
	nanFloat.partRecords[1].originalFloat = 0 / 0
	check(not RecoveryResultValidator.validate(nanFloat).ok, "NaN collectible float must fail")
	local infiniteHealth = copy(recovery)
	infiniteHealth.partRecords[1].mechanicalHealth = math.huge
	check(not RecoveryResultValidator.validate(infiniteHealth).ok, "infinite mechanical health must fail")
	local reusedOperation = copy(recovery)
	reusedOperation.generationSeed += 1
	check(RecoveryResultValidator.validate(reusedOperation).ok, "conflict fixture must remain structurally valid")
	check(secured.integration:registerCommittedRecovery(reusedOperation).code == ErrorCodes.CONFLICT, "same recovery ID with different facts must conflict")
	local duplicateVehicle = generatedRecovery(OPERATION_B, recovery.generationSeed, 123)
	check(duplicateVehicle.vehicleRecord.uid == recovery.vehicleRecord.uid, "deterministic conflict fixture must reuse vehicle identity")
	check(secured.integration:registerCommittedRecovery(duplicateVehicle).code == ErrorCodes.CONFLICT, "one VehicleInstanceId cannot register under another recovery")

	local extraReceiptField = copy(receipt)
	extraReceiptField.originalFloat = 0
	check(not RecoveryDiscoveryReceiptValidator.validate(extraReceiptField).ok, "receipt schema must reject hidden or unknown fields")
	local duplicateReceiptPart = copy(receipt)
	local firstPartId = nil
	for _, partId in duplicateReceiptPart.installedPartInstanceIds do
		if firstPartId == nil then firstPartId = partId else
			for slotDefinitionId in duplicateReceiptPart.installedPartInstanceIds do
				if duplicateReceiptPart.installedPartInstanceIds[slotDefinitionId] ~= firstPartId then
					duplicateReceiptPart.installedPartInstanceIds[slotDefinitionId] = firstPartId
					break
				end
			end
			break
		end
	end
	check(not RecoveryDiscoveryReceiptValidator.validate(duplicateReceiptPart).ok, "receipt must reject duplicate part identities")
	check(secured.integration:getRegistration("bad").code == ErrorCodes.VALIDATION_FAILED, "malformed recovery lookup must fail")

	-- Registration failures roll inspection back and prevent economic settlement.
	local rollbackInspection = InspectionService.new({ contentRegistry = ContentRegistry, clock = function() return 92_000 end })
	local rejectingLedger = {
		registerRecovery = function(_self: any, _recovery: any)
			return Result.err(ErrorCodes.CONFLICT, "error.test.reject_ledger")
		end,
	}
	local rollbackIntegration = RecoveryDiscoveryIntegrationService.new({
		inspectionService = rollbackInspection,
		provenanceLedgerService = rejectingLedger,
	})
	local rollbackRecovery = generatedRecovery(OPERATION_C, 88, 123)
	check(rollbackIntegration:registerCommittedRecovery(rollbackRecovery).code == ErrorCodes.CONFLICT, "provenance rejection must fail the integration")
	check(rollbackInspection:beginInspection(123, rollbackRecovery.vehicleRecord.uid).code == ErrorCodes.NOT_FOUND, "failed provenance registration must roll inspection back")

	local failedHookHarness = harness(91, function(_recovery: any)
		return Result.err(ErrorCodes.CONFLICT, "error.test.prepared_hook")
	end)
	local failedBalance = failedHookHarness.balance()
	local failedCommit = failedHookHarness.recoveryService:recover({
		operationId = OPERATION_C,
		playerUserId = 123,
		poolId = "municipal_tow_load",
	})
	check(failedCommit.code == ErrorCodes.CONFLICT, "failed domain integration must abort the recovery transaction")
	check(failedHookHarness.balance() == failedBalance, "failed integration must not charge currency")
	check(failedHookHarness.recoveryService:getRecovery(OPERATION_C).code == ErrorCodes.NOT_FOUND, "failed integration must not expose a committed recovery")

	-- Entity locks reject re-entrant conflicting work and always release at the boundary.
	local lockIntegration = nil
	local reentrantOutcome = nil
	local rejectFirst = true
	local fakeInspection = {
		registerRecovery = function(_self: any, lockedRecovery: any)
			if rejectFirst then
				rejectFirst = false
				reentrantOutcome = lockIntegration:registerCommittedRecovery(lockedRecovery)
				return Result.err(ErrorCodes.CONFLICT, "error.test.reentrant")
			end
			return Result.ok({ vehicleId = lockedRecovery.vehicleRecord.uid })
		end,
		removeRecovery = function(_self: any, _vehicleId: string, _recoveryId: string) return Result.ok(true) end,
	}
	local fakeLedger = {
		registerRecovery = function(_self: any, lockedRecovery: any)
			return Result.ok({ entityCount = #lockedRecovery.partRecords + 1 })
		end,
	}
	lockIntegration = RecoveryDiscoveryIntegrationService.new({
		inspectionService = fakeInspection,
		provenanceLedgerService = fakeLedger,
	})
	local lockedRecovery = generatedRecovery(OPERATION_C, 93, 123)
	check(lockIntegration:registerCommittedRecovery(lockedRecovery).code == ErrorCodes.CONFLICT, "outer re-entrant fixture must reject")
	check(reentrantOutcome ~= nil and reentrantOutcome.code == ErrorCodes.CONFLICT, "active vehicle and operation locks must reject re-entry")
	local afterRelease = lockIntegration:registerCommittedRecovery(lockedRecovery)
	check(afterRelease.ok, "failed integration must release all operation and entity locks")

	return checks
end

return table.freeze(RecoveryDiscoveryIntegrationTest)
