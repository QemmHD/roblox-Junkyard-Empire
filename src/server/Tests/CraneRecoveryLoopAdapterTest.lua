--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local BuildConfig = require(Shared.Config.BuildConfig)
local FeatureFlags = require(Shared.Config.FeatureFlags)
local ContentRegistry = require(Shared.Definitions.ContentRegistry)
local PartRecordTypes = require(Shared.Types.PartRecordTypes)
local ErrorCodes = require(Shared.Util.ErrorCodes)
local Result = require(Shared.Util.Result)

local WreckPoolRegistry = require(script.Parent.Parent.Definitions.WreckPoolRegistry)
local InspectionService = require(script.Parent.Parent.Services.InspectionService)
local PartRemovalService = require(script.Parent.Parent.Services.PartRemovalService)
local ProvenanceLedgerService = require(script.Parent.Parent.Services.ProvenanceLedgerService)
local RecoveryDiscoveryIntegrationService = require(script.Parent.Parent.Services.RecoveryDiscoveryIntegrationService)
local RecoveryExperienceService = require(script.Parent.Parent.Services.RecoveryExperienceService)
local RecoveryPartLoopService = require(script.Parent.Parent.Services.RecoveryPartLoopService)

local CraneRecoveryLoopAdapterTest = {}

local OWNER_USER_ID = 123
local OTHER_USER_ID = 789
local SESSION_ID = "session_61000000-0000-4000-8000-000000000001"
local RECOVERY_OPERATION = "op_61000000-0000-4000-8000-000000000001"
local SECOND_RECOVERY_OPERATION = "op_61000000-0000-4000-8000-000000000002"
local REMOVAL_OPERATION = "op_61000000-0000-4000-8000-000000000003"
local STORE_OPERATION = "op_61000000-0000-4000-8000-000000000004"
local QUICK_SELL_OPERATION = "op_61000000-0000-4000-8000-000000000005"

local HIDDEN_COMMIT_FIELDS = {
	conditionBandId = true,
	mechanicalHealthPercent = true,
	mileage = true,
	historyDefinitionId = true,
	estimatedMinimum = true,
	estimatedMaximum = true,
	quickSellOffer = true,
	originalFloat = true,
	matchingNumbers = true,
	deliveryOperationId = true,
}

local function copy(value: any): any
	if type(value) ~= "table" then return value end
	local result = {}
	for key, child in value do result[copy(key)] = copy(child) end
	return result
end

local function containsHiddenCommitField(value: any, seen: {[any]: boolean}?): boolean
	if type(value) ~= "table" then return false end
	local visited = seen or {}
	if visited[value] then return false end
	visited[value] = true
	for key, child in value do
		if type(key) == "string" and HIDDEN_COMMIT_FIELDS[key] then return true end
		if containsHiddenCommitField(child, visited) then return true end
	end
	return false
end

local function operationIdFactory(namespace: string): () -> string
	local sequence = 100
	return function()
		sequence += 1
		return string.format("op_%s-0000-4000-8000-%012d", namespace, sequence)
	end
end

local function historyIdFactory(): () -> string
	local sequence = 100
	return function()
		sequence += 1
		return string.format("history_63000000-0000-4000-8000-%012d", sequence)
	end
end

local function partById(parts: {any}, partId: string): any
	for _, partRecord in parts do
		if partRecord.uid == partId then return partRecord end
	end
	return nil
end

local function startRequest(operationId: string): any
	return {
		operationId = operationId,
		poolId = "collector_recovery",
		reducedMotion = true,
	}
end

local function makeConnectedHarness(): any
	local now = 170_000
	local seed = 400
	local seedCalls = 0
	local ledger = ProvenanceLedgerService.new({
		clock = function() return now end,
		eventIdFactory = historyIdFactory(),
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
		operationIdFactory = operationIdFactory("62000000"),
	})
	local experience = RecoveryExperienceService.new({
		poolRegistry = WreckPoolRegistry,
		contentRegistry = ContentRegistry,
		initialCash = 50_000,
		initialAccessTier = 3,
		initialStorageCapacity = 2,
		clock = function() return now end,
		seedSource = function()
			seed += 1
			seedCalls += 1
			return seed
		end,
		recoveryPartLoopService = loop,
		deliveryOperationIdFactory = operationIdFactory("64000000"),
	})
	return {
		experience = experience,
		loop = loop,
		ledger = ledger,
		seedCalls = function() return seedCalls end,
		advanceClock = function() now += 1 end,
	}
end

local function makeFakeExperience(fakeLoop: any, deliveryOperationIdFactory: (() -> string)?): any
	local now = 180_000
	local seedCalls = 0
	local experience = RecoveryExperienceService.new({
		poolRegistry = WreckPoolRegistry,
		contentRegistry = ContentRegistry,
		initialCash = 50_000,
		initialAccessTier = 3,
		clock = function() return now end,
		seedSource = function()
			seedCalls += 1
			return 401
		end,
		recoveryPartLoopService = fakeLoop,
		deliveryOperationIdFactory = deliveryOperationIdFactory or operationIdFactory("65000000"),
	})
	experience:beginSession(OWNER_USER_ID, SESSION_ID)
	return experience, function() return seedCalls end
end

function CraneRecoveryLoopAdapterTest.run(): number
	local checks = 0
	local function check(condition: boolean, message: string)
		if not condition then error(message, 2) end
		checks += 1
	end

	check(BuildConfig.Phase == 3 and BuildConfig.BuildVersion == "0.5.3-crane-recovery-loop-adapter", "adapter build identity must be explicit")
	check(BuildConfig.FeatureFlagVersion >= 11, "adapter feature flags must be versioned")
	check(FeatureFlags.CraneRecoveryVerticalSlice and FeatureFlags.RecoveryPartLoopInfrastructure, "crane and connected-loop dependencies must both be enabled")
	check(FeatureFlags.RemoteEndpoints and FeatureFlags.Acquisition, "only the reviewed Phase 3 intent boundary may be active")
	check(not FeatureFlags.Inspection and not FeatureFlags.Persistence and not FeatureFlags.EconomyMutations and not FeatureFlags.Monetization, "inspection endpoint, persistence, live economy, and commerce must remain disabled")

	local harness = makeConnectedHarness()
	local experience = harness.experience
	local loop = harness.loop
	local begun = experience:beginSession(OWNER_USER_ID, SESSION_ID)
	check(begun.ok and begun.value.cash == 50_000, "connected session must begin in development memory")
	local cashBefore = begun.value.cash
	local started = experience:startRecovery(OWNER_USER_ID, startRequest(RECOVERY_OPERATION))
	check(started.ok and not started.replayed, "crane recovery must commit through the connected pre-settlement gate")
	check(harness.seedCalls() == 1, "one committed recovery must consume one server seed")
	check(started.value.state.cash < cashBefore, "successful connected recovery must charge only the server-defined cost")
	check(started.value.commit.vehicleId ~= nil and started.value.commit.vehicleDefinitionId == "ironclad_mule_01", "committed presentation may identify the awarded vehicle")
	check(started.value.commit.state == "InTransit", "committed client state must begin in transit")
	check(not containsHiddenCommitField(started.value.commit), "committed presentation must omit undiscovered condition, value, float, matching, and delivery authority")
	check(started.value.commit.rarityTier ~= nil and started.value.commit.visualFamily ~= nil, "reveal may retain bounded vehicle-result presentation facts")

	local recovery = experience:getCommittedRecovery(RECOVERY_OPERATION)
	check(recovery.ok and recovery.value.vehicleRecord.uid == started.value.commit.vehicleId, "presentation must reference the exact committed RecoveryResult vehicle")
	local activeBeforeDelivery = loop:getServerState(recovery.value.vehicleRecord.uid)
	check(activeBeforeDelivery.ok and activeBeforeDelivery.value.recoveryId == recovery.value.auditId, "pre-settlement gate must register the exact recovery in the active loop")
	check(activeBeforeDelivery.value.vehicleRecord.state == "InTransit", "active vehicle must remain in transit until the crane checkpoint")
	check(#activeBeforeDelivery.value.partRecords == #recovery.value.partRecords and #activeBeforeDelivery.value.partRecords > 0, "active wreck must retain every exact generated part")
	for _, generatedPart in recovery.value.partRecords do
		local activePart = partById(activeBeforeDelivery.value.partRecords, generatedPart.uid)
		check(activePart ~= nil, "every generated ItemInstanceId must enter the active wreck")
		check(activePart.originalFloat == generatedPart.originalFloat and activePart.matchingNumbers == generatedPart.matchingNumbers, "active registration cannot reroll float or matching identity")
		check(activePart.location.vehicleId == recovery.value.vehicleRecord.uid and activePart.location.slotDefinitionId == generatedPart.location.slotDefinitionId, "active part must retain its exact vehicle and slot")
	end
	check(loop:beginInspection(OWNER_USER_ID, recovery.value.vehicleRecord.uid).code == ErrorCodes.INVALID_STATE, "in-transit wreck cannot be inspected")
	check(loop:beginInspection(OTHER_USER_ID, recovery.value.vehicleRecord.uid).code == ErrorCodes.UNAUTHORIZED, "non-owner cannot inspect a committed wreck")

	local replay = experience:startRecovery(OWNER_USER_ID, startRequest(RECOVERY_OPERATION))
	check(replay.ok and replay.replayed and replay.value.commit.vehicleId == started.value.commit.vehicleId, "exact recovery retry must replay the same client-safe commit")
	check(harness.seedCalls() == 1 and not containsHiddenCommitField(replay.value.commit), "recovery retry cannot reroll or reveal hidden facts")
	check(experience:beginReveal(OWNER_USER_ID, RECOVERY_OPERATION).ok, "committed result must enter reveal")
	check(experience:beginDelivery(OWNER_USER_ID, RECOVERY_OPERATION).ok, "reveal must advance to crane delivery")
	local delivered = experience:completeDelivery(OWNER_USER_ID, RECOVERY_OPERATION)
	check(delivered.ok and delivered.value.commit.state == "Stored", "crane completion must return a stored client state")
	check(delivered.value.state.presentation.stage == "AwaitingDisposition", "presentation may advance only after authoritative delivery succeeds")
	check(not containsHiddenCommitField(delivered.value.commit), "delivery completion cannot reveal inspection facts")
	local activeAfterDelivery = loop:getServerState(recovery.value.vehicleRecord.uid)
	check(activeAfterDelivery.ok and activeAfterDelivery.value.vehicleRecord.state == "Stored", "crane checkpoint must transition the exact active vehicle to Stored")
	check(experience:completeDelivery(OWNER_USER_ID, RECOVERY_OPERATION).code == ErrorCodes.INVALID_STATE, "late presentation callback cannot complete delivery twice")
	check(loop:getServerState(recovery.value.vehicleRecord.uid).value.vehicleRecord.state == "Stored", "late callback rejection cannot disturb authoritative state")

	local initialInspection = loop:beginInspection(OWNER_USER_ID, recovery.value.vehicleRecord.uid)
	check(initialInspection.ok and next(initialInspection.value.view.known) == nil, "stored wreck must begin with no generated facts revealed")
	local walkaround = loop:performInspectionAction(OWNER_USER_ID, recovery.value.vehicleRecord.uid, "inspection_walkaround")
	check(walkaround.ok and walkaround.value.view.known.vehicleIdentity ~= nil and walkaround.value.view.known.basicCondition ~= nil, "walkaround must reveal only basic vehicle facts")
	check(walkaround.value.view.known.components == nil, "walkaround cannot reveal installed parts")
	local survey = loop:performInspectionAction(OWNER_USER_ID, recovery.value.vehicleRecord.uid, "inspection_component_survey")
	check(survey.ok and survey.value.view.known.components ~= nil, "component survey must reveal the installed inventory")
	local discoveredState = loop:getServerState(recovery.value.vehicleRecord.uid).value
	for _, partRecord in discoveredState.partRecords do
		check(partRecord.discovery.discoveredAt ~= nil and partRecord.discovery.originalDiscovererUserId == OWNER_USER_ID, "component survey must atomically discover every installed part")
	end
	local serial = loop:performInspectionAction(OWNER_USER_ID, recovery.value.vehicleRecord.uid, "inspection_serial_verification")
	check(serial.ok and serial.value.view.known.components[1].origin ~= nil, "serial verification must gate originality and matching facts")
	local measured = loop:performInspectionAction(OWNER_USER_ID, recovery.value.vehicleRecord.uid, "inspection_collector_measurement")
	check(measured.ok and measured.value.view.known.components[1].collectorIdentity ~= nil, "collector measurement must gate exact float facts")
	for _, component in measured.value.view.known.components do
		if component.present then
			local authoritativePart = partById(discoveredState.partRecords, component.itemInstanceId)
			check(authoritativePart ~= nil and component.collectorIdentity.originalFloat == authoritativePart.originalFloat, "revealed float must equal the permanent server fact")
		end
	end

	local removalTarget = nil
	for _, partRecord in discoveredState.partRecords do
		if partRecord.location.state == PartRecordTypes.LocationStates.Installed then removalTarget = partRecord break end
	end
	check(removalTarget ~= nil, "connected recovery fixture must retain a removable installed part")
	local removed = loop:removePart({
		operationId = REMOVAL_OPERATION,
		actorUserId = OWNER_USER_ID,
		vehicleId = recovery.value.vehicleRecord.uid,
		partId = removalTarget.uid,
		slotDefinitionId = removalTarget.location.slotDefinitionId,
	})
	check(removed.ok and removed.value.itemInstanceId == removalTarget.uid, "connected crane wreck must remove the exact discovered part")
	local afterRemoval = loop:getServerState(recovery.value.vehicleRecord.uid).value
	local removedPart = partById(afterRemoval.partRecords, removalTarget.uid)
	check(removedPart.location.state == PartRecordTypes.LocationStates.Inventory, "removed part must occupy owned abstract storage only")
	check(removedPart.originalFloat == removalTarget.originalFloat and removedPart.matchingNumbers == removalTarget.matchingNumbers, "part removal cannot alter permanent collectible identity")
	check(afterRemoval.vehicleRecord.installedPartIds[removalTarget.location.slotDefinitionId] == nil, "vehicle must clear the exact removed slot")
	local currentView = loop:getInspectionView(OWNER_USER_ID, recovery.value.vehicleRecord.uid).value.view
	for _, component in currentView.known.components do
		if component.slotDefinitionId == removalTarget.location.slotDefinitionId then
			check(not component.present and component.itemInstanceId == nil, "post-removal projection must not leak stale item identity")
		end
	end

	check(experience:quickSellVehicle(OWNER_USER_ID, { operationId = QUICK_SELL_OPERATION, recoveryOperationId = RECOVERY_OPERATION }).code == ErrorCodes.INVALID_STATE, "quick sell must remain locked until an inspected sale contract exists")
	local stored = experience:storeVehicle(OWNER_USER_ID, { operationId = STORE_OPERATION, recoveryOperationId = RECOVERY_OPERATION })
	check(stored.ok and stored.value.disposition == "Stored" and stored.value.vehicleId == recovery.value.vehicleRecord.uid, "safe Store disposition must retain the same delivered vehicle")
	check(stored.value.state.storage.used == 1, "Store must consume exactly one development-memory slot")
	local storedReplay = experience:storeVehicle(OWNER_USER_ID, { operationId = STORE_OPERATION, recoveryOperationId = RECOVERY_OPERATION })
	check(storedReplay.ok and storedReplay.replayed and storedReplay.value.vehicleId == stored.value.vehicleId, "Store retry cannot duplicate the vehicle")
	local completedRecoveryRetry = experience:startRecovery(OWNER_USER_ID, startRequest(RECOVERY_OPERATION))
	check(completedRecoveryRetry.code == ErrorCodes.CONFLICT, "a fully stored recovery operation cannot reopen the crane intake")
	check(harness.seedCalls() == 1 and experience:getState(OWNER_USER_ID).value.intake == nil, "post-disposition recovery replay cannot reroll or recreate intake")

	-- Presentation recovery is a delivery failsafe, not a second award path.
	local recoveryStarted = experience:startRecovery(OWNER_USER_ID, startRequest(SECOND_RECOVERY_OPERATION))
	check(recoveryStarted.ok and experience:beginReveal(OWNER_USER_ID, SECOND_RECOVERY_OPERATION).ok, "second committed recovery must enter reveal")
	local secondRecovery = experience:getCommittedRecovery(SECOND_RECOVERY_OPERATION).value
	local recoveredPresentation = experience:recoverPresentation(OWNER_USER_ID, SECOND_RECOVERY_OPERATION)
	check(recoveredPresentation.ok and recoveredPresentation.value.presentationRecovered, "presentation failure must recover the committed vehicle")
	check(recoveredPresentation.value.commit.vehicleId == secondRecovery.vehicleRecord.uid and recoveredPresentation.value.commit.state == "Stored", "recovery path must preserve the exact committed award")
	check(loop:getServerState(secondRecovery.vehicleRecord.uid).value.vehicleRecord.state == "Stored", "presentation recovery must complete authoritative delivery")
	local recoveredReplay = experience:recoverPresentation(OWNER_USER_ID, SECOND_RECOVERY_OPERATION)
	check(recoveredReplay.ok and recoveredReplay.value.commit.vehicleId == secondRecovery.vehicleRecord.uid, "presentation recovery retry must replay without another vehicle")
	check(not containsHiddenCommitField(recoveredReplay.value.commit), "failsafe recovery cannot expose undiscovered facts")

	-- Registration rejection must happen before the recovery charge commits.
	local registrationCalls = 0
	local rejectedLoop = {
		registerCommittedRecovery = function(_self: any, _recovery: any)
			registrationCalls += 1
			return Result.err(ErrorCodes.PERSISTENCE_UNAVAILABLE, "error.test.registration_rejected")
		end,
		completeDelivery = function(_self: any, _request: any)
			error("delivery must not run after registration rejection")
		end,
	}
	local rejectedExperience, rejectedSeedCalls = makeFakeExperience(rejectedLoop, nil)
	local rejectedCash = rejectedExperience:getState(OWNER_USER_ID).value.cash
	local registrationRejected = rejectedExperience:startRecovery(OWNER_USER_ID, startRequest(RECOVERY_OPERATION))
	check(registrationRejected.code == ErrorCodes.PERSISTENCE_UNAVAILABLE and registrationCalls == 1, "active-wreck registration rejection must abort recovery settlement")
	check(rejectedSeedCalls() == 1, "registration gate must inspect one generated server result")
	local rejectedState = rejectedExperience:getState(OWNER_USER_ID).value
	check(rejectedState.cash == rejectedCash and rejectedState.intake == nil and rejectedState.recoveryCount == 0, "registration rejection cannot charge or create client intake")

	-- Delivery failure must keep both presentation and authoritative intent retryable.
	local deliveryRequests = {}
	local acceptDelivery = false
	local deliveryLoop = {
		registerCommittedRecovery = function(_self: any, _recovery: any) return Result.ok(true) end,
		completeDelivery = function(_self: any, request: any)
			table.insert(deliveryRequests, copy(request))
			if not acceptDelivery then return Result.err(ErrorCodes.PERSISTENCE_UNAVAILABLE, "error.test.delivery_rejected") end
			return Result.ok({ operationId = request.operationId, vehicleId = request.vehicleId, state = "Stored" })
		end,
	}
	local deliveryExperience = makeFakeExperience(deliveryLoop, operationIdFactory("66000000"))
	local deliveryStarted = deliveryExperience:startRecovery(OWNER_USER_ID, startRequest(RECOVERY_OPERATION))
	check(deliveryStarted.ok and not containsHiddenCommitField(deliveryStarted.value.commit), "fake adapter fixture must still use the redacted commit")
	check(deliveryExperience:beginReveal(OWNER_USER_ID, RECOVERY_OPERATION).ok and deliveryExperience:beginDelivery(OWNER_USER_ID, RECOVERY_OPERATION).ok, "delivery-failure fixture must reach the crane checkpoint")
	local deliveryRejected = deliveryExperience:completeDelivery(OWNER_USER_ID, RECOVERY_OPERATION)
	check(deliveryRejected.code == ErrorCodes.PERSISTENCE_UNAVAILABLE, "authoritative delivery rejection must surface explicitly")
	local stillDelivering = deliveryExperience:getState(OWNER_USER_ID).value
	check(stillDelivering.presentation.stage == "Delivering" and stillDelivering.intake.state == "InTransit", "failed authoritative delivery cannot advance presentation")
	check(deliveryExperience:recoverPresentation(OWNER_USER_ID, RECOVERY_OPERATION).code == ErrorCodes.PERSISTENCE_UNAVAILABLE, "failsafe must also respect authoritative delivery rejection")
	check(#deliveryRequests == 2 and deliveryRequests[1].operationId == deliveryRequests[2].operationId, "delivery retries must reuse one server-generated operation ID")
	acceptDelivery = true
	local deliveryRetry = deliveryExperience:completeDelivery(OWNER_USER_ID, RECOVERY_OPERATION)
	check(deliveryRetry.ok and deliveryRetry.value.commit.state == "Stored", "delivery must resume after the authoritative dependency recovers")
	check(deliveryRequests[3].operationId == deliveryRequests[1].operationId, "successful retry cannot substitute a new delivery operation")
	check(deliveryRequests[3].actorUserId == OWNER_USER_ID and deliveryRequests[3].recoveryId == RECOVERY_OPERATION, "delivery adapter must derive owner and recovery identity server-side")
	check(deliveryExperience:quickSellVehicle(OWNER_USER_ID, { operationId = QUICK_SELL_OPERATION, recoveryOperationId = RECOVERY_OPERATION }).code == ErrorCodes.INVALID_STATE, "connected mode must reject the legacy uninspected quick-sell path")

	-- Invalid server operation generation fails before seed, charge, or registration.
	local invalidRegistrationCalls = 0
	local invalidLoop = {
		registerCommittedRecovery = function(_self: any, _recovery: any)
			invalidRegistrationCalls += 1
			return Result.ok(true)
		end,
		completeDelivery = function(_self: any, _request: any) return Result.ok(true) end,
	}
	local invalidExperience, invalidSeedCalls = makeFakeExperience(invalidLoop, function() return "client-operation" end)
	local invalidCash = invalidExperience:getState(OWNER_USER_ID).value.cash
	check(invalidExperience:startRecovery(OWNER_USER_ID, startRequest(RECOVERY_OPERATION)).code == ErrorCodes.INTERNAL_FAILURE, "invalid server delivery operation must fail closed")
	check(invalidSeedCalls() == 0 and invalidRegistrationCalls == 0, "invalid delivery identity must fail before RNG and collectible registration")
	check(invalidExperience:getState(OWNER_USER_ID).value.cash == invalidCash, "invalid delivery identity cannot charge the player")

	return checks
end

return table.freeze(CraneRecoveryLoopAdapterTest)
