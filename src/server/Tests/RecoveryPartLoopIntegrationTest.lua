--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local BuildConfig = require(Shared.Config.BuildConfig)
local FeatureFlags = require(Shared.Config.FeatureFlags)
local PhaseThreeConfig = require(Shared.Config.PhaseThreeConfig)
local RecoveryPartLoopConfig = require(Shared.Config.RecoveryPartLoopConfig)
local ContentRegistry = require(Shared.Definitions.ContentRegistry)
local PartRecordTypes = require(Shared.Types.PartRecordTypes)
local ProvenanceTypes = require(Shared.Types.ProvenanceTypes)
local ErrorCodes = require(Shared.Util.ErrorCodes)
local Id = require(Shared.Util.Id)
local DeliveryReceiptValidator = require(Shared.Validation.DeliveryReceiptValidator)
local DiscoveryWriteSetValidator = require(Shared.Validation.DiscoveryWriteSetValidator)
local RecoveryResultValidator = require(Shared.Validation.RecoveryResultValidator)
local WreckPoolRegistry = require(script.Parent.Parent.Definitions.WreckPoolRegistry)
local InspectionService = require(script.Parent.Parent.Services.InspectionService)
local PartRemovalService = require(script.Parent.Parent.Services.PartRemovalService)
local ProvenanceLedgerService = require(script.Parent.Parent.Services.ProvenanceLedgerService)
local RecoveryDiscoveryIntegrationService = require(script.Parent.Parent.Services.RecoveryDiscoveryIntegrationService)
local RecoveryGenerationService = require(script.Parent.Parent.Services.RecoveryGenerationService)
local RecoveryPartLoopService = require(script.Parent.Parent.Services.RecoveryPartLoopService)
local RecoveryService = require(script.Parent.Parent.Services.RecoveryService)
local SalvageGuaranteeService = require(script.Parent.Parent.Services.SalvageGuaranteeService)

local RecoveryPartLoopIntegrationTest = {}

local OWNER_USER_ID = 123
local OTHER_USER_ID = 789
local RECOVERY_OPERATION = "op_50000000-0000-4000-8000-000000000001"
local DELIVERY_OPERATION = "op_50000000-0000-4000-8000-000000000002"
local REMOVAL_OPERATION = "op_50000000-0000-4000-8000-000000000003"
local OTHER_REMOVAL_OPERATION = "op_50000000-0000-4000-8000-000000000004"
local WRONG_SLOT_OPERATION = "op_50000000-0000-4000-8000-000000000005"
local REENTRANT_REMOVAL_OPERATION = "op_50000000-0000-4000-8000-000000000006"
local DIRECT_DISCOVERY_OPERATION = "op_50000000-0000-4000-8000-000000000007"
local INVENTORY_REMOVAL_OPERATION = "op_50000000-0000-4000-8000-000000000008"

local FORBIDDEN_CLIENT_FIELDS = {
	originalFloat = true,
	minFloat = true,
	maxFloat = true,
	wearSeed = true,
	wearPatternSeed = true,
	mechanicalHealth = true,
	originalityType = true,
	matchingNumbers = true,
	originalVehicleId = true,
	originalVehicleSerial = true,
	provenance = true,
	marketData = true,
	price = true,
	value = true,
}

local function copy(value: any): any
	if type(value) ~= "table" then return value end
	local result = {}
	for key, child in value do result[copy(key)] = copy(child) end
	return result
end

local function countEntries(value: any): number
	local count = 0
	for _ in value do count += 1 end
	return count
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

local function containsForbiddenClientField(value: any): boolean
	if type(value) ~= "table" then return false end
	for key, child in value do
		if type(key) == "string" and FORBIDDEN_CLIENT_FIELDS[key] then return true end
		if containsForbiddenClientField(child) then return true end
	end
	return false
end

local function fixtureSeed(): number
	for seed = 401, 900 do
		local generated = RecoveryGenerationService.generate(WreckPoolRegistry.byId.collector_recovery, {
			operationId = RECOVERY_OPERATION,
			playerUserId = OWNER_USER_ID,
			seed = seed,
			timestamp = 150_000,
			guaranteeState = SalvageGuaranteeService.createState(),
		}, ContentRegistry)
		if generated.ok and #generated.value.partRecords >= 3 then return seed end
	end
	error("recovery-part-loop fixture must contain at least three parts", 2)
end

local function operationIdFactory(): () -> string
	local sequence = 100
	return function()
		sequence += 1
		return string.format("op_51000000-0000-4000-8000-%012d", sequence)
	end
end

local function historyIdFactory(): () -> string
	local sequence = 100
	return function()
		sequence += 1
		return string.format("history_52000000-0000-4000-8000-%012d", sequence)
	end
end

local function harness(options: any?): any
	local settings = options or {}
	local now = 150_000
	local balance = 50_000
	local seed = settings.seed or fixtureSeed()
	local ledger = ProvenanceLedgerService.new({
		clock = function() return now end,
		eventIdFactory = settings.eventIdFactory or historyIdFactory(),
		onAppend = settings.onAppend,
		onAppendBatch = settings.onAppendBatch,
	})
	local inspection = InspectionService.new({
		contentRegistry = ContentRegistry,
		clock = function() return now end,
	})
	local integration = RecoveryDiscoveryIntegrationService.new({
		inspectionService = inspection,
		provenanceLedgerService = ledger,
	})
	local partRemoval = PartRemovalService.new({
		provenanceLedger = ledger,
		contentRegistry = ContentRegistry,
		clock = function() return now end,
	})
	local loop = RecoveryPartLoopService.new({
		recoveryDiscoveryIntegration = integration,
		inspectionService = inspection,
		provenanceLedgerService = ledger,
		partRemovalService = partRemoval,
		contentRegistry = ContentRegistry,
		clock = function() return now end,
		operationIdFactory = settings.operationIdFactory or operationIdFactory(),
	})
	local recoveryService = RecoveryService.new({
		poolRegistry = WreckPoolRegistry,
		contentRegistry = ContentRegistry,
		seedSource = function() return seed end,
		getBalance = function(_playerUserId: number, _currencyDefinitionId: string) return balance end,
		setBalance = function(_playerUserId: number, _currencyDefinitionId: string, amount: number) balance = amount end,
		getAccessTier = function(_playerUserId: number) return 3 end,
		clock = function() return now end,
		onRecoveryPrepared = function(recovery: any) return loop:registerCommittedRecovery(recovery) end,
	})
	return {
		loop = loop,
		ledger = ledger,
		inspection = inspection,
		integration = integration,
		partRemoval = partRemoval,
		recoveryService = recoveryService,
		balance = function() return balance end,
		advanceClock = function() now += 1 end,
	}
end

local function recover(h: any): any
	return h.recoveryService:recover({
		operationId = RECOVERY_OPERATION,
		playerUserId = OWNER_USER_ID,
		poolId = "collector_recovery",
	})
end

local function deliver(h: any, recovery: any, operationId: string?): any
	return h.loop:completeDelivery({
		operationId = operationId or DELIVERY_OPERATION,
		actorUserId = OWNER_USER_ID,
		recoveryId = recovery.auditId,
		vehicleId = recovery.vehicleRecord.uid,
	})
end

local function removalRequest(operationId: string, recovery: any, partRecord: any, actorUserId: number?): any
	return {
		operationId = operationId,
		actorUserId = actorUserId or OWNER_USER_ID,
		vehicleId = recovery.vehicleRecord.uid,
		partId = partRecord.uid,
		slotDefinitionId = partRecord.location.slotDefinitionId,
	}
end

local function historyCount(ledger: any, entityType: string, entityId: string): number
	local history = ledger:getHistory(entityType, entityId)
	if not history.ok then return -1 end
	return #history.value
end

local function findPart(records: {any}, partId: string): any
	for _, partRecord in records do
		if partRecord.uid == partId then return partRecord end
	end
	return nil
end

function RecoveryPartLoopIntegrationTest.run(): number
	local checks = 0
	local function check(condition: boolean, message: string)
		if not condition then error(message, 2) end
		checks += 1
	end

	check(BuildConfig.BuildVersion == "0.5.2-recovery-discovery-part-removal"
		or BuildConfig.BuildVersion == "0.5.3-crane-recovery-loop-adapter", "connected loop must use an approved integration build")
	check(BuildConfig.FeatureFlagVersion >= 10 and FeatureFlags.RecoveryPartLoopInfrastructure, "connected loop infrastructure must be explicitly versioned")
	check(FeatureFlags.RecoveryDiscoveryIntegrationInfrastructure and FeatureFlags.PartRemovalInfrastructure, "both reviewed parent foundations must remain enabled")
	check((not FeatureFlags.RemoteEndpoints and not FeatureFlags.Acquisition)
		or (BuildConfig.Phase == 3 and FeatureFlags.CraneRecoveryVerticalSlice and FeatureFlags.RemoteEndpoints and FeatureFlags.Acquisition), "connected loop may coexist only with the reviewed Phase 3 intent boundary")
	check(not FeatureFlags.Inspection, "collector inspection must remain server-only and owner-gated")
	check(not FeatureFlags.Persistence and not FeatureFlags.EconomyMutations and not FeatureFlags.Monetization, "connected loop must add no persistence or commerce")
	check(RecoveryPartLoopConfig.DeliveryFromState == "InTransit" and RecoveryPartLoopConfig.DeliveryToState == "Stored", "delivery transition must stay explicit")
	check(RecoveryPartLoopConfig.VehicleDiscoveryActionDefinitionId == "inspection_walkaround", "walkaround must own vehicle discovery")
	check(RecoveryPartLoopConfig.PartDiscoveryActionDefinitionId == "inspection_component_survey", "component survey must own part discovery")
	local projectRemoteCount = 0
	local defaultChatRemotes = ReplicatedStorage:FindFirstChild("DefaultChatSystemChatEvents")
	for _, descendant in ReplicatedStorage:GetDescendants() do
		local isRemote = descendant:IsA("RemoteEvent") or descendant:IsA("RemoteFunction")
		local isPlatformChatRemote = defaultChatRemotes ~= nil and descendant:IsDescendantOf(defaultChatRemotes)
		if isRemote and not isPlatformChatRemote then projectRemoteCount += 1 end
	end
	if BuildConfig.Phase == 3 and FeatureFlags.CraneRecoveryVerticalSlice then
		-- Bootstrap and the Phase 3 runtime are sibling server scripts, so the runtime may
		-- not have created its approved intent pair when this synchronous test reaches it.
		check(projectRemoteCount == 0 or projectRemoteCount == 2, "connected loop may observe only the reviewed Phase 3 intent pair")
		local phaseThreeRemotes = ReplicatedStorage:FindFirstChild(PhaseThreeConfig.RemoteFolderName)
		local intentRemote = if phaseThreeRemotes then phaseThreeRemotes:FindFirstChild(PhaseThreeConfig.IntentRemoteName) else nil
		local stateRemote = if phaseThreeRemotes then phaseThreeRemotes:FindFirstChild(PhaseThreeConfig.StateRemoteName) else nil
		check(projectRemoteCount == 0 or (intentRemote ~= nil and intentRemote:IsA("RemoteFunction")), "Phase 3 intent boundary must retain its approved RemoteFunction")
		check(projectRemoteCount == 0 or (stateRemote ~= nil and stateRemote:IsA("RemoteEvent")), "Phase 3 state boundary must retain its approved RemoteEvent")
	else
		check(projectRemoteCount == 0, "server-only connected loop must introduce no remotes")
	end

	local capturedDiscoveryWriteSet = nil
	local main = harness({
		onAppendBatch = function(writeSet: any)
			if writeSet.discoveryDefinitionId ~= nil then capturedDiscoveryWriteSet = writeSet end
			return true
		end,
	})
	local startingBalance = main.balance()
	check(main.recoveryService:recover({
		operationId = RECOVERY_OPERATION,
		playerUserId = OWNER_USER_ID,
		poolId = "collector_recovery",
		originalFloat = 0.00001,
	}).code == ErrorCodes.VALIDATION_FAILED, "client cannot supply OriginalFloat to the crane roll")
	check(main.recoveryService:recover({
		operationId = RECOVERY_OPERATION,
		playerUserId = OWNER_USER_ID,
		poolId = "collector_recovery",
		matchingNumbers = true,
	}).code == ErrorCodes.VALIDATION_FAILED, "client cannot supply matching numbers to the crane roll")
	check(main.balance() == startingBalance, "malformed crane requests must not charge")

	local committed = recover(main)
	check(committed.ok and RecoveryResultValidator.validate(committed.value).ok, "server recovery must commit before the loop activates")
	local recovery = committed.value
	check(recovery.vehicleRecord.state == "InTransit", "newly committed wreck must begin in transit")
	check(main.loop:beginInspection(OWNER_USER_ID, recovery.vehicleRecord.uid).code == ErrorCodes.INVALID_STATE, "in-transit wreck cannot be inspected")
	check(main.loop:removePart(removalRequest(REMOVAL_OPERATION, recovery, recovery.partRecords[1])).code == ErrorCodes.INVALID_STATE, "in-transit wreck cannot be dismantled")
	local initialState = main.loop:getServerState(recovery.vehicleRecord.uid)
	check(initialState.ok and initialState.value.vehicleRecord.uid == recovery.vehicleRecord.uid, "active aggregate must retain the exact generated vehicle")
	check(initialState.value.recoveryId == recovery.auditId and #initialState.value.partRecords == #recovery.partRecords, "active aggregate must retain recovery and every part")
	for _, partRecord in initialState.value.partRecords do
		local definition = ContentRegistry.parts[partRecord.definitionId]
		check(partRecord.originalFloat >= definition.minFloat and partRecord.originalFloat <= definition.maxFloat, "active part float must honor definition bounds")
		check(partRecord.discovery.discoveredAt == nil, "active parts must begin undiscovered")
	end

	local injectedDelivery = {
		operationId = DELIVERY_OPERATION,
		actorUserId = OWNER_USER_ID,
		recoveryId = recovery.auditId,
		vehicleId = recovery.vehicleRecord.uid,
		price = 1,
	}
	check(main.loop:completeDelivery(injectedDelivery).code == ErrorCodes.VALIDATION_FAILED, "delivery must reject client price injection")
	check(main.loop:completeDelivery({
		operationId = DELIVERY_OPERATION,
		actorUserId = OTHER_USER_ID,
		recoveryId = recovery.auditId,
		vehicleId = recovery.vehicleRecord.uid,
	}).code == ErrorCodes.UNAUTHORIZED, "non-owner cannot complete another player's delivery")
	check(main.loop:completeDelivery({
		operationId = DELIVERY_OPERATION,
		actorUserId = 0 / 0,
		recoveryId = recovery.auditId,
		vehicleId = recovery.vehicleRecord.uid,
	}).code == ErrorCodes.VALIDATION_FAILED, "NaN delivery actor must fail")
	check(main.loop:completeDelivery({
		operationId = DELIVERY_OPERATION,
		actorUserId = math.huge,
		recoveryId = recovery.auditId,
		vehicleId = recovery.vehicleRecord.uid,
	}).code == ErrorCodes.VALIDATION_FAILED, "infinite delivery actor must fail")

	main.advanceClock()
	local delivered = deliver(main, recovery)
	check(delivered.ok and DeliveryReceiptValidator.validate(delivered.value).ok, "authoritative delivery must create a valid client-safe receipt")
	check(delivered.value.vehicleId == recovery.vehicleRecord.uid and delivered.value.recoveryId == recovery.auditId, "delivery receipt must preserve exact wreck identity")
	check(delivered.value.ownerUserId == OWNER_USER_ID and delivered.value.state == "Stored", "delivery must preserve ownership and enter Stored")
	check(not containsForbiddenClientField(delivered.value), "delivery receipt must not expose collectible or economic facts")
	check(table.isfrozen(delivered.value), "delivery receipt must be immutable")
	local deliveredState = main.loop:getServerState(recovery.vehicleRecord.uid)
	check(deliveredState.value.vehicleRecord.state == "Stored", "authoritative active vehicle must transition to Stored")
	check(deliveredState.value.vehicleRecord.ownerUserId == OWNER_USER_ID, "delivery must not alter ownership")
	local deliveryReplay = deliver(main, recovery)
	check(deliveryReplay.ok and deliveryReplay.replayed and deliveryReplay.value.completedAt == delivered.value.completedAt, "delivery retry must replay without a second transition")
	check(main.loop:completeDelivery({
		operationId = DELIVERY_OPERATION,
		actorUserId = OWNER_USER_ID,
		recoveryId = "op_50000000-0000-4000-8000-000000000099",
		vehicleId = recovery.vehicleRecord.uid,
	}).code == ErrorCodes.CONFLICT, "delivery operation ID reuse with changed intent must conflict")

	check(main.loop:beginInspection(OTHER_USER_ID, recovery.vehicleRecord.uid).code == ErrorCodes.UNAUTHORIZED, "non-owner cannot inspect the stored wreck")
	local begun = main.loop:beginInspection(OWNER_USER_ID, recovery.vehicleRecord.uid)
	check(begun.ok and next(begun.value.view.known) == nil, "initial inspection must reveal no hidden facts")
	check(not containsKey(begun.value.view, "originalFloat") and not containsKey(begun.value.view, "matchingNumbers"), "initial projection must omit collector truth")
	check(main.loop:performInspectionAction(OWNER_USER_ID, recovery.vehicleRecord.uid, "inspection_serial_verification").code == ErrorCodes.INVALID_STATE, "progressive inspection prerequisites must remain enforced")

	main.advanceClock()
	local walkaround = main.loop:performInspectionAction(OWNER_USER_ID, recovery.vehicleRecord.uid, "inspection_walkaround")
	check(walkaround.ok and walkaround.value.view.known.vehicleIdentity.vehicleDefinitionId == recovery.vehicleRecord.definitionId, "walkaround must reveal the exact vehicle identity")
	check(walkaround.value.view.known.components == nil, "walkaround must not reveal components")
	local afterWalkaround = main.loop:getServerState(recovery.vehicleRecord.uid).value
	check(afterWalkaround.vehicleRecord.provenance.discoveredAt ~= nil, "walkaround must authoritatively discover the vehicle")
	check(afterWalkaround.vehicleRecord.provenance.originalDiscovererUserId == OWNER_USER_ID, "vehicle discoverer must be server-derived")
	check(historyCount(main.ledger, ProvenanceTypes.EntityTypes.Vehicle, recovery.vehicleRecord.uid) == 2, "vehicle lineage must append one discovery event")

	main.advanceClock()
	local survey = main.loop:performInspectionAction(OWNER_USER_ID, recovery.vehicleRecord.uid, "inspection_component_survey")
	check(survey.ok and survey.value.view.known.components ~= nil, "component survey must reveal current installed components")
	check(capturedDiscoveryWriteSet ~= nil and DiscoveryWriteSetValidator.validate(capturedDiscoveryWriteSet).ok, "component discovery must produce a valid atomic write set")
	check(#capturedDiscoveryWriteSet.partRecords == #recovery.partRecords, "discovery bundle must include every installed part exactly once")
	local afterSurvey = main.loop:getServerState(recovery.vehicleRecord.uid).value
	for _, partRecord in afterSurvey.partRecords do
		check(partRecord.discovery.discoveredAt ~= nil and partRecord.discovery.originalDiscovererUserId == OWNER_USER_ID, "component survey must discover every exact installed part")
		check(historyCount(main.ledger, ProvenanceTypes.EntityTypes.Part, partRecord.uid) == 2, "each part must have genesis plus discovery lineage")
	end
	check(not containsKey(survey.value.view, "originalFloat") and not containsKey(survey.value.view, "matchingNumbers"), "component survey must still hide matching and float facts")

	local targetComponent = nil
	for _, component in survey.value.view.known.components do
		if component.present then targetComponent = component break end
	end
	check(targetComponent ~= nil and Id.isUniqueId(targetComponent.itemInstanceId, "part"), "survey must expose a real unique part identity")
	local targetPartBefore = findPart(afterSurvey.partRecords, targetComponent.itemInstanceId)
	check(targetPartBefore ~= nil, "surveyed identity must resolve to the active exact part")
	local originalFloat = targetPartBefore.originalFloat
	local originalWearSeed = targetPartBefore.wearSeed
	local originalWearPatternSeed = targetPartBefore.wearPatternSeed
	local originalMatchingNumbers = targetPartBefore.matchingNumbers
	local originalVehicleId = targetPartBefore.originalVehicleId

	main.advanceClock()
	local serial = main.loop:performInspectionAction(OWNER_USER_ID, recovery.vehicleRecord.uid, "inspection_serial_verification")
	check(serial.ok and containsKey(serial.value.view, "matchingNumbers"), "serial verification must reveal server matching truth")
	check(not containsKey(serial.value.view, "originalFloat"), "serial verification must not reveal float early")
	main.advanceClock()
	local collector = main.loop:performInspectionAction(OWNER_USER_ID, recovery.vehicleRecord.uid, "inspection_collector_measurement")
	check(collector.ok and containsKey(collector.value.view, "originalFloat"), "collector measurement must reveal permanent float")

	local injectedRemoval = removalRequest(REMOVAL_OPERATION, recovery, targetPartBefore)
	injectedRemoval.originalFloat = 0.00001
	check(main.loop:removePart(injectedRemoval).code == ErrorCodes.VALIDATION_FAILED, "client cannot submit a replacement float during removal")
	check(main.loop:removePart(removalRequest(OTHER_REMOVAL_OPERATION, recovery, targetPartBefore, OTHER_USER_ID)).code == ErrorCodes.UNAUTHORIZED, "non-owner cannot remove the part")
	local wrongSlotPart = nil
	for _, partRecord in afterSurvey.partRecords do
		if partRecord.location.slotDefinitionId ~= targetPartBefore.location.slotDefinitionId then wrongSlotPart = partRecord break end
	end
	check(wrongSlotPart ~= nil, "fixture must provide a distinct wrong slot")
	local wrongSlotRequest = removalRequest(WRONG_SLOT_OPERATION, recovery, targetPartBefore)
	wrongSlotRequest.slotDefinitionId = wrongSlotPart.location.slotDefinitionId
	check(main.loop:removePart(wrongSlotRequest).code == ErrorCodes.CONFLICT, "server must reject an incorrect installation slot")

	main.advanceClock()
	local removed = main.loop:removePart(removalRequest(REMOVAL_OPERATION, recovery, targetPartBefore))
	check(removed.ok and removed.value.itemInstanceId == targetPartBefore.uid, "removal must move the exact discovered part")
	check(removed.value.locationState == PartRecordTypes.LocationStates.Inventory, "removed part must enter owned part storage")
	check(not containsForbiddenClientField(removed.value), "removal receipt must not leak collector or economic facts")
	local afterRemoval = main.loop:getServerState(recovery.vehicleRecord.uid).value
	local targetPartAfter = findPart(afterRemoval.partRecords, targetPartBefore.uid)
	check(targetPartAfter ~= nil and targetPartAfter.uid == targetPartBefore.uid, "removal must never clone or replace the part instance")
	check(targetPartAfter.location.state == PartRecordTypes.LocationStates.Inventory, "authoritative part must have one inventory location")
	check(targetPartAfter.location.vehicleId == nil and targetPartAfter.location.slotDefinitionId == nil, "inventory part cannot remain installed")
	check(afterRemoval.vehicleRecord.installedPartIds[targetPartBefore.location.slotDefinitionId] == nil, "vehicle slot must clear atomically")
	check(targetPartAfter.location.ownerUserId == OWNER_USER_ID and afterRemoval.vehicleRecord.ownerUserId == OWNER_USER_ID, "removal must preserve ownership")
	check(targetPartAfter.originalFloat == originalFloat, "removal must preserve OriginalFloat exactly")
	check(targetPartAfter.wearSeed == originalWearSeed and targetPartAfter.wearPatternSeed == originalWearPatternSeed, "removal must preserve wear identity")
	check(targetPartAfter.matchingNumbers == originalMatchingNumbers and targetPartAfter.originalVehicleId == originalVehicleId, "removal must preserve matching-number lineage")
	check(targetPartAfter.discovery.discoveredAt == targetPartBefore.discovery.discoveredAt, "removal must preserve discovery evidence")
	check(historyCount(main.ledger, ProvenanceTypes.EntityTypes.Vehicle, recovery.vehicleRecord.uid) == 3, "vehicle lineage must contain creation, discovery, and removal")
	check(historyCount(main.ledger, ProvenanceTypes.EntityTypes.Part, targetPartAfter.uid) == 3, "part lineage must contain creation, discovery, and removal")

	local currentView = main.loop:getInspectionView(OWNER_USER_ID, recovery.vehicleRecord.uid)
	local removedSlotProjection = nil
	for _, component in currentView.value.view.known.components do
		if component.slotDefinitionId == targetPartBefore.location.slotDefinitionId then removedSlotProjection = component break end
	end
	check(removedSlotProjection ~= nil and removedSlotProjection.present == false, "current client projection must show the removed slot as empty")
	check(removedSlotProjection.itemInstanceId == nil and not containsForbiddenClientField(removedSlotProjection), "empty slot projection must expose no stale part identity")
	local vehicleHistoryBeforeReplay = historyCount(main.ledger, ProvenanceTypes.EntityTypes.Vehicle, recovery.vehicleRecord.uid)
	local partHistoryBeforeReplay = historyCount(main.ledger, ProvenanceTypes.EntityTypes.Part, targetPartAfter.uid)
	local removalReplay = main.loop:removePart(removalRequest(REMOVAL_OPERATION, recovery, targetPartBefore))
	check(removalReplay.ok and removalReplay.replayed, "removal retry must replay the committed receipt")
	check(historyCount(main.ledger, ProvenanceTypes.EntityTypes.Vehicle, recovery.vehicleRecord.uid) == vehicleHistoryBeforeReplay, "removal replay must not duplicate vehicle history")
	check(historyCount(main.ledger, ProvenanceTypes.EntityTypes.Part, targetPartAfter.uid) == partHistoryBeforeReplay, "removal replay must not duplicate part history")
	check(main.loop:removePart(removalRequest(INVENTORY_REMOVAL_OPERATION, recovery, targetPartBefore)).code == ErrorCodes.CONFLICT, "new operation cannot remove the same inventory part again")
	local secondInstalledPart = nil
	for _, partRecord in afterRemoval.partRecords do
		if partRecord.location.state == PartRecordTypes.LocationStates.Installed then secondInstalledPart = partRecord break end
	end
	check(secondInstalledPart ~= nil, "fixture must retain another installed part")
	check(main.loop:removePart(removalRequest(REMOVAL_OPERATION, recovery, secondInstalledPart)).code == ErrorCodes.CONFLICT, "committed operation ID cannot target another part")
	check(table.isfrozen(afterRemoval) and table.isfrozen(afterRemoval.partRecords), "server state snapshots must be immutable copies")
	local stateMutation = pcall(function() afterRemoval.partRecords[1].originalFloat = 0 end)
	check(not stateMutation, "callers cannot mutate authoritative active records")

	-- Discovery batch failures must commit neither part lineage nor inspection progress.
	local acceptDiscoveryBatch = false
	local sinkFailure = harness({
		onAppendBatch = function(writeSet: any)
			if writeSet.discoveryDefinitionId ~= nil then return acceptDiscoveryBatch end
			return true
		end,
	})
	local failedRecovery = recover(sinkFailure).value
	check(deliver(sinkFailure, failedRecovery).ok, "sink-failure fixture delivery must complete")
	check(sinkFailure.loop:beginInspection(OWNER_USER_ID, failedRecovery.vehicleRecord.uid).ok, "sink-failure inspection must begin")
	check(sinkFailure.loop:performInspectionAction(OWNER_USER_ID, failedRecovery.vehicleRecord.uid, "inspection_walkaround").ok, "sink-failure walkaround must succeed")
	local failedSurvey = sinkFailure.loop:performInspectionAction(OWNER_USER_ID, failedRecovery.vehicleRecord.uid, "inspection_component_survey")
	check(failedSurvey.code == ErrorCodes.PERSISTENCE_UNAVAILABLE, "rejected discovery batch must fail explicitly")
	local failedState = sinkFailure.loop:getServerState(failedRecovery.vehicleRecord.uid).value
	for _, partRecord in failedState.partRecords do
		check(partRecord.discovery.discoveredAt == nil, "failed discovery batch must leave every part undiscovered")
		check(historyCount(sinkFailure.ledger, ProvenanceTypes.EntityTypes.Part, partRecord.uid) == 1, "failed discovery batch must append no partial lineage")
	end
	local failedProgress = sinkFailure.loop:getInspectionView(OWNER_USER_ID, failedRecovery.vehicleRecord.uid)
	check(failedProgress.ok and failedProgress.value.progress.revision == 1, "failed discovery batch must not commit inspection progress")
	check(failedProgress.value.view.known.components == nil, "failed discovery batch must not reveal components")
	acceptDiscoveryBatch = true
	check(sinkFailure.loop:performInspectionAction(OWNER_USER_ID, failedRecovery.vehicleRecord.uid, "inspection_component_survey").ok, "discovery action must be retryable after durability recovers")

	-- Duplicate generated event IDs must fail the complete component bundle atomically.
	local eventCalls = 0
	local collision = harness({
		eventIdFactory = function()
			eventCalls += 1
			if eventCalls == 1 then return "history_53000000-0000-4000-8000-000000000001" end
			return "history_53000000-0000-4000-8000-000000000099"
		end,
	})
	local collisionRecovery = recover(collision).value
	check(deliver(collision, collisionRecovery).ok, "collision fixture delivery must complete")
	check(collision.loop:beginInspection(OWNER_USER_ID, collisionRecovery.vehicleRecord.uid).ok, "collision inspection must begin")
	check(collision.loop:performInspectionAction(OWNER_USER_ID, collisionRecovery.vehicleRecord.uid, "inspection_walkaround").ok, "collision walkaround must consume the first unique event ID")
	check(collision.loop:performInspectionAction(OWNER_USER_ID, collisionRecovery.vehicleRecord.uid, "inspection_component_survey").code == ErrorCodes.CONFLICT, "duplicate event IDs must reject the component bundle")
	local collisionState = collision.loop:getServerState(collisionRecovery.vehicleRecord.uid).value
	for _, partRecord in collisionState.partRecords do
		check(partRecord.discovery.discoveredAt == nil, "event collision must leave all parts undiscovered")
		check(historyCount(collision.ledger, ProvenanceTypes.EntityTypes.Part, partRecord.uid) == 1, "event collision must append no part history")
	end
	check(collision.loop:getInspectionView(OWNER_USER_ID, collisionRecovery.vehicleRecord.uid).value.progress.revision == 1, "event collision must not advance progress")

	-- Aggregate locks must reject reentrant conflicting removal while discovery is preparing.
	local reentrantLoop: any = nil
	local reentrantRecovery: any = nil
	local reentrantPart: any = nil
	local reentrantOutcome: any = nil
	local reentrant = harness({
		onAppendBatch = function(writeSet: any)
			if writeSet.discoveryDefinitionId ~= nil and reentrantOutcome == nil then
				reentrantOutcome = reentrantLoop:removePart(removalRequest(REENTRANT_REMOVAL_OPERATION, reentrantRecovery, reentrantPart))
			end
			return true
		end,
	})
	reentrantLoop = reentrant.loop
	reentrantRecovery = recover(reentrant).value
	reentrantPart = reentrantRecovery.partRecords[1]
	check(deliver(reentrant, reentrantRecovery).ok, "reentrant fixture delivery must complete")
	check(reentrant.loop:beginInspection(OWNER_USER_ID, reentrantRecovery.vehicleRecord.uid).ok, "reentrant inspection must begin")
	check(reentrant.loop:performInspectionAction(OWNER_USER_ID, reentrantRecovery.vehicleRecord.uid, "inspection_walkaround").ok, "reentrant walkaround must complete")
	check(reentrant.loop:performInspectionAction(OWNER_USER_ID, reentrantRecovery.vehicleRecord.uid, "inspection_component_survey").ok, "outer discovery bundle must complete")
	check(reentrantOutcome ~= nil and reentrantOutcome.code == ErrorCodes.CONFLICT, "reentrant removal must conflict on active aggregate locks")
	local reentrantState = reentrant.loop:getServerState(reentrantRecovery.vehicleRecord.uid).value
	check(findPart(reentrantState.partRecords, reentrantPart.uid).location.state == PartRecordTypes.LocationStates.Installed, "reentrant rejection must not move the part")

	-- Standalone bundle and output validation must fail closed on malformed relationships and injection.
	local directRecovery = RecoveryGenerationService.generate(WreckPoolRegistry.byId.collector_recovery, {
		operationId = RECOVERY_OPERATION,
		playerUserId = OWNER_USER_ID,
		seed = fixtureSeed(),
		timestamp = 150_000,
		guaranteeState = SalvageGuaranteeService.createState(),
	}, ContentRegistry).value
	local directLedger = ProvenanceLedgerService.new({
		clock = function() return 150_100 end,
		eventIdFactory = historyIdFactory(),
	})
	check(directLedger:registerRecovery(directRecovery).ok, "direct discovery fixture must register")
	local directVehicle = copy(directRecovery.vehicleRecord)
	directVehicle.state = "Stored"
	local directInput = {
		operationId = DIRECT_DISCOVERY_OPERATION,
		actorUserId = OWNER_USER_ID,
		expectedOwnerUserId = OWNER_USER_ID,
		discoveryDefinitionId = "inspection_component_survey",
		relatedVehicleId = directVehicle.uid,
	}
	local incompleteParts = copy(directRecovery.partRecords)
	table.remove(incompleteParts)
	check(directLedger:appendDiscoveryBundle(directVehicle, incompleteParts, directInput).code == ErrorCodes.CONFLICT, "discovery bundle must include every installed part")
	local duplicateParts = copy(directRecovery.partRecords)
	duplicateParts[2] = copy(duplicateParts[1])
	check(directLedger:appendDiscoveryBundle(directVehicle, duplicateParts, directInput).code == ErrorCodes.CONFLICT, "discovery bundle must reject duplicate ItemInstanceId")
	local injectedInput = copy(directInput)
	injectedInput.originalFloat = 0.00001
	check(directLedger:appendDiscoveryBundle(directVehicle, directRecovery.partRecords, injectedInput).code == ErrorCodes.VALIDATION_FAILED, "discovery bundle must reject client float input")
	local unauthorizedInput = copy(directInput)
	unauthorizedInput.actorUserId = OTHER_USER_ID
	check(directLedger:appendDiscoveryBundle(directVehicle, directRecovery.partRecords, unauthorizedInput).code == ErrorCodes.UNAUTHORIZED, "discovery bundle must enforce owner authority")
	local directBundle = directLedger:appendDiscoveryBundle(directVehicle, directRecovery.partRecords, directInput)
	check(directBundle.ok and DiscoveryWriteSetValidator.validate(directBundle.value).ok, "valid complete discovery bundle must commit")
	local directReplay = directLedger:appendDiscoveryBundle(directVehicle, directRecovery.partRecords, directInput)
	check(directReplay.ok and directReplay.replayed, "discovery bundle retry must be idempotent")
	local injectedWriteSet = copy(directBundle.value)
	injectedWriteSet.clientValue = 9_999_999
	check(not DiscoveryWriteSetValidator.validate(injectedWriteSet).ok, "discovery write set must reject economic injection")
	local duplicateEventWriteSet = copy(directBundle.value)
	duplicateEventWriteSet.events[2] = copy(duplicateEventWriteSet.events[1])
	check(not DiscoveryWriteSetValidator.validate(duplicateEventWriteSet).ok, "discovery write set must reject duplicate events")
	local detachedWriteSet = copy(directBundle.value)
	detachedWriteSet.partRecords[1].location.state = PartRecordTypes.LocationStates.Inventory
	detachedWriteSet.partRecords[1].location.vehicleId = nil
	detachedWriteSet.partRecords[1].location.slotDefinitionId = nil
	check(not DiscoveryWriteSetValidator.validate(detachedWriteSet).ok, "discovery write set must reject detached part relationships")

	local duplicateRecovery = copy(recovery)
	duplicateRecovery.partRecords[2].uid = duplicateRecovery.partRecords[1].uid
	duplicateRecovery.partRecordIds[2] = duplicateRecovery.partRecords[1].uid
	check(not RecoveryResultValidator.validate(duplicateRecovery).ok, "duplicate generated part identity must fail before active registration")
	check(RecoveryPartLoopService.setClientFloat == nil and RecoveryPartLoopService.setMatchingNumbers == nil, "connected loop must expose no client authority setters")
	check(countEntries(afterRemoval.vehicleRecord.installedPartIds) == #recovery.partRecords - 1, "exactly one installation link must move during one removal")
	return checks
end

return table.freeze(RecoveryPartLoopIntegrationTest)
