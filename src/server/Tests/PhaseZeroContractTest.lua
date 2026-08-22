--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local AnalyticsDispatcher = require(script.Parent.Parent.Services.AnalyticsDispatcher)
local IdService = require(script.Parent.Parent.Services.IdService)
local MemoryPersistenceAdapter = require(script.Parent.Parent.Adapters.MemoryPersistenceAdapter)
local PersistenceContract = require(script.Parent.Parent.Adapters.PersistenceContract)
local PlayerProfileFactory = require(script.Parent.Parent.Domain.PlayerProfileFactory)
local RemoteSecurityService = require(script.Parent.Parent.Services.RemoteSecurityService)
local StructuredLogger = require(script.Parent.Parent.Services.StructuredLogger)
local TransactionBoundary = require(script.Parent.Parent.Services.TransactionBoundary)

local AnalyticsEventValidator = require(Shared.Validation.AnalyticsEventValidator)
local PartRecordValidator = require(Shared.Validation.PartRecordValidator)
local PlayerProfileValidator = require(Shared.Validation.PlayerProfileValidator)
local RemoteIntentValidator = require(Shared.Validation.RemoteIntentValidator)
local TransactionValidator = require(Shared.Validation.TransactionValidator)
local VehicleRecordValidator = require(Shared.Validation.VehicleRecordValidator)
local ContentRegistry = require(Shared.Definitions.ContentRegistry)
local ErrorCodes = require(Shared.Util.ErrorCodes)
local Id = require(Shared.Util.Id)
local Result = require(Shared.Util.Result)
local VehicleTypes = require(Shared.Types.VehicleTypes)
local BuildConfig = require(Shared.Config.BuildConfig)
local FeatureFlags = require(Shared.Config.FeatureFlags)

local PhaseZeroContractTest = {}

local VEHICLE_ID = "veh_11111111-1111-4111-8111-111111111111"
local PART_ID = "part_22222222-2222-4222-8222-222222222222"
local OPERATION_ID = "op_33333333-3333-4333-8333-333333333333"
local OPERATION_ID_2 = "op_33333333-3333-4333-8333-333333333334"
local SESSION_ID = "session_44444444-4444-4444-8444-444444444444"
local SESSION_ID_2 = "session_44444444-4444-4444-8444-444444444445"
local HISTORY_ID = "history_55555555-5555-4555-8555-555555555555"

local function copy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local result = {}
	for key, child in value do
		result[copy(key)] = copy(child)
	end
	return result
end

local function makeVehicleRecord()
	return {
		schemaVersion = 2,
		uid = VEHICLE_ID,
		definitionId = "ironclad_mule_01",
		contentVersion = 3,
		generationSeed = 12345,
		vehicleHistorySeed = 54321,
		vehicleSerial = "IM-1982-ABC123",
		state = "Stored",
		ownerUserId = 123,
		configuration = {
			trimDefinitionId = "ironclad_mule_utility_trim",
			optionDefinitionIds = { factory_tow_package = true },
		},
		acquisition = {
			sourceDefinitionId = "starter_yard_source",
			sourceRegionDefinitionId = "starter_region",
			acquiredAt = 1000,
			operationId = OPERATION_ID,
		},
		condition = { body = 0.45, powertrain = 0.6, interior = 0.5 },
		mileage = 145000,
		originality = 0.8,
		colors = { originalColorDefinitionId = "oxide_red", currentColorDefinitionId = "oxide_red" },
		matchingNumbersPotential = true,
		installedPartIds = { engine_slot = PART_ID },
		removedPartHistory = {},
		discoveries = { revealedTraitDefinitionIds = { factory_tow_package = true } },
		restoration = { state = "Untouched", completedRepairDefinitionIds = {}, historyEventIds = {} },
		customization = { appliedDefinitionIds = {} },
		valuation = {
			currencyDefinitionId = "cash",
			estimatedMinimum = 2400,
			estimatedMaximum = 3200,
			valuedAt = 1000,
		},
		provenance = {
			tagDefinitionIds = { local_business_owner = true },
			historyEventIds = { HISTORY_ID },
			originalDiscovererUserId = 123,
			discoveredAt = 1000,
		},
		marketData = { lastSalePrice = nil, highestSalePrice = nil, previousOwnerCount = 0, auctionCount = 0 },
		lockedByOperationId = nil,
		createdAt = 1000,
		updatedAt = 1000,
	}
end

local function makePartRecord()
	return {
		schemaVersion = 2,
		uid = PART_ID,
		definitionId = "ironclad_mule_engine_block_01",
		contentVersion = 1,
		categoryDefinitionId = "engine",
		originalFloat = 0.35,
		wearSeed = 111,
		wearPatternSeed = 222,
		mechanicalHealth = 0.65,
		configurationDefinitionId = "utility_engine_configuration",
		originalityType = "FactoryOriginal",
		matchingNumbers = true,
		originalVehicleId = VEHICLE_ID,
		originalVehicleSerial = "IM-1982-ABC123",
		restoration = { state = "Untouched", visualQuality = 0, historyEventIds = {} },
		discovery = { discoveredAt = 1000, originalDiscovererUserId = 123 },
		provenance = { tagDefinitionIds = { generated_part = true }, historyEventIds = {} },
		marketData = { lastSalePrice = nil, highestSalePrice = nil, previousOwnerCount = 0, auctionCount = 0 },
		value = {
			currencyDefinitionId = "cash",
			lastEstimatedAmount = 800,
			valuedAt = 1000,
		},
		location = {
			state = "Installed",
			ownerUserId = 123,
			vehicleId = VEHICLE_ID,
			slotDefinitionId = "engine_slot",
		},
		lockedByOperationId = nil,
		createdAt = 1000,
		updatedAt = 1000,
	}
end

local function makeTransaction(operationId: string)
	return {
		operationId = operationId,
		transactionDefinitionId = "vehicle_purchase",
		intentDefinitionId = "request_purchase_vehicle",
		actorUserId = 123,
		createdAt = 1000,
		payload = { vehicleId = VEHICLE_ID },
	}
end

local function purchasePayload(operationId: string)
	return {
		operationId = operationId,
		vehicleId = VEHICLE_ID,
	}
end

function PhaseZeroContractTest.run(): number
	local checks = 0
	local function check(condition: boolean, message: string)
		if not condition then
			error(message, 2)
		end
		checks += 1
	end

	-- Stable IDs
	check(Id.isDefinitionId("ironclad_mule_01"), "definition ID should be valid")
	check(not Id.isDefinitionId("Ironclad Mule"), "display names must not be machine IDs")
	check(Id.isUniqueId(VEHICLE_ID, "veh"), "vehicle UUID should be valid")
	check(Id.isUniqueId(PART_ID, "part"), "part UUID should be valid")
	check(Id.isOperationId(OPERATION_ID), "operation UUID should be valid")
	check(not Id.isOperationId(VEHICLE_ID), "vehicle ID must not pass as operation ID")
	check(Id.isSessionId(SESSION_ID), "session UUID should be valid")
	check(not Id.isUniqueId("veh_not-a-uuid", "veh"), "malformed UUID must fail")
	check(Id.isUniqueId(IdService.newUniqueId("veh"), "veh"), "server vehicle ID generator must produce valid identity")
	check(Id.isOperationId(IdService.newOperationId()), "server operation ID generator must produce valid identity")
	check(Id.isSessionId(IdService.newSessionId()), "server session ID generator must produce valid identity")
	check(FeatureFlags.RemoteEndpoints == false or (BuildConfig.Phase == 3 and FeatureFlags.CraneRecoveryVerticalSlice), "remotes must remain locked except for the approved Phase 3 intent boundary")
	check(FeatureFlags.AnalyticsDispatch == false, "platform analytics dispatch must remain feature-locked")

	-- PlayerProfile contract and migration assumptions
	local profile = PlayerProfileFactory.create(123, 1000)
	check(PlayerProfileValidator.validate(profile).ok, "default profile should validate")
	check(profile.profileId == "profile_123", "profile identity must derive from user ID")
	check(#profile.vehicleIds == 0 and #profile.partIds == 0, "profile must use empty reference lists")
	check(profile.currencies.cash == 0 and profile.currencies.scrap_material == 0, "default currencies must be inert")
	local invalidSchema = copy(profile)
	invalidSchema.schemaVersion = -1
	check(PlayerProfileValidator.validate(invalidSchema).code == ErrorCodes.VALIDATION_FAILED, "negative schema must fail")
	local oldSchema = copy(profile)
	oldSchema.schemaVersion = 0
	check(PlayerProfileValidator.validate(oldSchema).code == ErrorCodes.MIGRATION_REQUIRED, "old schema must request migration")
	local futureSchema = copy(profile)
	futureSchema.schemaVersion = 2
	check(PlayerProfileValidator.validate(futureSchema).code == ErrorCodes.SCHEMA_UNSUPPORTED, "future schema must be quarantined")
	local wrongType = copy(profile)
	wrongType.userId = "123"
	check(not PlayerProfileValidator.validate(wrongType).ok, "wrong profile field type must fail")
	local missingField = copy(profile)
	missingField.property = nil
	check(not PlayerProfileValidator.validate(missingField).ok, "missing required profile field must fail")
	local badReference = copy(profile)
	badReference.vehicleIds = { "ironclad_mule_01" }
	check(not PlayerProfileValidator.validate(badReference).ok, "definition ID cannot replace vehicle UUID")

	-- VehicleRecord contract
	local vehicle = makeVehicleRecord()
	check(VehicleRecordValidator.validate(vehicle).ok, "valid vehicle should pass")
	check(vehicle.definitionId == "ironclad_mule_01", "vehicle must use immutable definition ID")
	local invalidVehicleState = copy(vehicle)
	invalidVehicleState.state = "Flying"
	check(VehicleRecordValidator.validate(invalidVehicleState).code == ErrorCodes.INVALID_STATE, "invalid vehicle state must fail distinctly")
	local invalidVehicleId = copy(vehicle)
	invalidVehicleId.uid = "ironclad_mule_01"
	check(not VehicleRecordValidator.validate(invalidVehicleId).ok, "vehicle definition ID cannot replace UUID")
	local invalidCondition = copy(vehicle)
	invalidCondition.condition.body = 1.5
	check(not VehicleRecordValidator.validate(invalidCondition).ok, "out-of-range vehicle condition must fail")
	local invalidValue = copy(vehicle)
	invalidValue.valuation.estimatedMinimum = 4000
	check(not VehicleRecordValidator.validate(invalidValue).ok, "inverted value range must fail")
	check(VehicleTypes.canTransition("Stored", "InBay"), "legal vehicle transition must pass")
	check(not VehicleTypes.canTransition("Candidate", "Sold"), "illegal vehicle transition must fail")

	-- PartRecord contract
	local part = makePartRecord()
	check(PartRecordValidator.validate(part).ok, "valid part should pass")
	local invalidPartId = copy(part)
	invalidPartId.uid = "standard_inline_engine_01"
	check(not PartRecordValidator.validate(invalidPartId).ok, "part definition ID cannot replace UUID")
	check(PartRecordValidator.validateAgainstDefinition(part, ContentRegistry.parts.ironclad_mule_engine_block_01).ok, "part must satisfy its immutable content definition")
	local invalidFloat = copy(part)
	invalidFloat.originalFloat = 0.99
	check(not PartRecordValidator.validateAgainstDefinition(invalidFloat, ContentRegistry.parts.ironclad_mule_engine_block_01).ok, "part float outside definition bounds must fail")
	local invalidPartState = copy(part)
	invalidPartState.location.state = "Installed"
	invalidPartState.location.vehicleId = nil
	check(PartRecordValidator.validate(invalidPartState).code == ErrorCodes.INVALID_STATE, "installed part requires vehicle reference")
	local invalidUninstalledState = copy(part)
	invalidUninstalledState.location.state = "Inventory"
	check(PartRecordValidator.validate(invalidUninstalledState).code == ErrorCodes.INVALID_STATE, "inventory part cannot retain install references")

	-- Transaction validation and replay boundary
	local request = makeTransaction(OPERATION_ID)
	check(TransactionValidator.validate(request).ok, "valid transaction request should pass")
	local malformedRequest = copy(request)
	malformedRequest.operationId = "bad_operation"
	check(not TransactionValidator.validate(malformedRequest).ok, "malformed transaction must fail")
	local observedResults = {}
	local boundary = TransactionBoundary.new({ onResult = function(result) table.insert(observedResults, result) end })
	local success = boundary:execute(request, {
		authorize = function() return true end,
		validatePreconditions = function() return true end,
	}, function() return Result.ok({ accepted = true }) end)
	check(success.ok, "authorized transaction should succeed")
	check(#observedResults == 1 and observedResults[1].ok == true, "transaction result hook should receive success")
	local replay = boundary:execute(request, nil, function() error("replay handler must not run") end)
	check(replay.ok and replay.replayed == true, "identical operation replay must return the committed result without executing twice")
	local unauthorizedBoundary = TransactionBoundary.new()
	local unauthorized = unauthorizedBoundary:execute(makeTransaction(OPERATION_ID_2), {
		authorize = function() return false end,
	}, function() return Result.ok(true) end)
	check(unauthorized.code == ErrorCodes.UNAUTHORIZED, "unauthorized transaction must fail")
	local invalidStateBoundary = TransactionBoundary.new()
	local invalidState = invalidStateBoundary:execute(makeTransaction("op_33333333-3333-4333-8333-333333333335"), {
		validatePreconditions = function() return false end,
	}, function() return Result.ok(true) end)
	check(invalidState.code == ErrorCodes.INVALID_STATE, "failed transaction precondition must be distinct")
	local rejectedBoundary = TransactionBoundary.new()
	local rejected = rejectedBoundary:execute(makeTransaction("op_33333333-3333-4333-8333-333333333336"), nil, function()
		return Result.err(ErrorCodes.CONFLICT, "error.test.conflict")
	end)
	check(rejected.code == ErrorCodes.CONFLICT, "handler rejection should propagate")
	local brokenBoundary = TransactionBoundary.new()
	local broken = brokenBoundary:execute(makeTransaction("op_33333333-3333-4333-8333-333333333337"), nil, function()
		error("internal detail")
	end)
	check(broken.code == ErrorCodes.INTERNAL_FAILURE, "handler exceptions must become safe internal failures")

	-- Remote intent security without creating RemoteEvents
	check(RemoteIntentValidator.validate("request_purchase_vehicle", purchasePayload(OPERATION_ID)).ok, "valid remote intent should pass schema")
	check(not RemoteIntentValidator.validate("request_purchase_vehicle", { operationId = OPERATION_ID }).ok, "missing remote argument must fail")
	check(not RemoteIntentValidator.validate("request_purchase_vehicle", { operationId = OPERATION_ID, vehicleId = VEHICLE_ID, pricePaid = 1 }).ok, "client-supplied price must be rejected")
	local remote = RemoteSecurityService.new(function() return 100 end)
	local allowed = remote:validateIntent({ userId = 123 }, "request_purchase_vehicle", purchasePayload(OPERATION_ID), {
		authorize = function() return true end,
		validateState = function() return true end,
		validateContext = function() return true end,
	})
	check(allowed.ok, "authorized intent should pass security boundary")
	local unauthorizedRemote = RemoteSecurityService.new(function() return 100 end)
	check(unauthorizedRemote:validateIntent({ userId = 123 }, "request_purchase_vehicle", purchasePayload(OPERATION_ID), {
		authorize = function() return false end,
	}).code == ErrorCodes.UNAUTHORIZED, "unauthorized intent must fail")
	local impossibleRemote = RemoteSecurityService.new(function() return 100 end)
	check(impossibleRemote:validateIntent({ userId = 123 }, "request_purchase_vehicle", purchasePayload(OPERATION_ID), {
		validateState = function() return false end,
	}).code == ErrorCodes.INVALID_STATE, "impossible state intent must fail")
	local malformedContextRemote = RemoteSecurityService.new(function() return 100 end)
	check(malformedContextRemote:validateIntent({ userId = "123" }, "request_purchase_vehicle", purchasePayload(OPERATION_ID), nil).code == ErrorCodes.UNAUTHORIZED, "malformed player context must fail")
	local limitedRemote = RemoteSecurityService.new(function() return 100 end)
	check(limitedRemote:validateIntent({ userId = 123 }, "request_purchase_vehicle", purchasePayload(OPERATION_ID), nil).ok, "first rate-limited intent should pass")
	check(limitedRemote:validateIntent({ userId = 123 }, "request_purchase_vehicle", purchasePayload(OPERATION_ID_2), nil).ok, "second rate-limited intent should pass")
	check(limitedRemote:validateIntent({ userId = 123 }, "request_purchase_vehicle", purchasePayload("op_33333333-3333-4333-8333-333333333338"), nil).code == ErrorCodes.RATE_LIMITED, "third immediate intent must be rate limited")

	-- Analytics contract and disabled sink abstraction
	local capturedEvents = {}
	local dispatcher = AnalyticsDispatcher.new(function(event) table.insert(capturedEvents, event) end, function() return 2000 end)
	local dispatched = dispatcher:dispatch({
		name = "foundation_contract_verified",
		version = 1,
		userId = 123,
		sessionId = SESSION_ID,
		properties = { test_count = 1 },
	})
	check(dispatched.ok, "valid analytics event should dispatch to test sink")
	check(#capturedEvents == 1 and capturedEvents[1].timestamp == 2000, "analytics dispatcher must add server context")
	check(type(capturedEvents[1].buildVersion) == "string", "analytics event requires build version")
	local unknownEvent = copy(dispatched.value)
	unknownEvent.name = "future_unregistered_event"
	check(AnalyticsEventValidator.validate(unknownEvent).code == ErrorCodes.NOT_FOUND, "unknown event must fail")
	local unknownVersion = copy(dispatched.value)
	unknownVersion.version = 2
	check(AnalyticsEventValidator.validate(unknownVersion).code == ErrorCodes.UNKNOWN_EVENT_VERSION, "unknown event version must fail")
	local malformedProperties = copy(dispatched.value)
	malformedProperties.properties = { nested = { secret = true } }
	check(not AnalyticsEventValidator.validate(malformedProperties).ok, "nested analytics properties must fail")
	local unknownProperty = copy(dispatched.value)
	unknownProperty.properties = { test_count = 1, unbounded_value = "no" }
	check(not AnalyticsEventValidator.validate(unknownProperty).ok, "event properties outside the dictionary must fail")
	local firstLoopEvents = {
		{ name = "session_started", properties = { is_new_player = true, entry_point = "studio_playtest" } },
		{ name = "vehicle_spawned", properties = { vehicle_id = VEHICLE_ID, vehicle_definition_id = "ironclad_mule_01", source_definition_id = "starter_yard_source" } },
		{ name = "vehicle_discovered", properties = { vehicle_id = VEHICLE_ID, vehicle_definition_id = "ironclad_mule_01", source_definition_id = "starter_yard_source" } },
		{ name = "vehicle_inspection_started", properties = { vehicle_id = VEHICLE_ID, vehicle_definition_id = "ironclad_mule_01", discovery_age_seconds = 4.5 } },
		{ name = "vehicle_inspection_completed", properties = { vehicle_id = VEHICLE_ID, vehicle_definition_id = "ironclad_mule_01", duration_seconds = 8.25, revealed_trait_count = 2 } },
		{ name = "vehicle_acquisition_attempted", properties = { vehicle_id = VEHICLE_ID, vehicle_definition_id = "ironclad_mule_01", acquisition_method_definition_id = "cash_purchase", price_amount = 1200, currency_definition_id = "cash" } },
		{ name = "vehicle_acquired", properties = { vehicle_id = VEHICLE_ID, vehicle_definition_id = "ironclad_mule_01", acquisition_method_definition_id = "cash_purchase", price_amount = 1200, currency_definition_id = "cash", operation_id = OPERATION_ID } },
		{ name = "vehicle_acquisition_rejected", properties = { vehicle_id = VEHICLE_ID, vehicle_definition_id = "ironclad_mule_01", reason_definition_id = "insufficient_funds" } },
		{ name = "vehicle_state_changed", properties = { vehicle_id = VEHICLE_ID, from_state = "Candidate", to_state = "Reserved", operation_id = OPERATION_ID } },
		{ name = "first_vehicle_acquired", properties = { vehicle_id = VEHICLE_ID, vehicle_definition_id = "ironclad_mule_01", elapsed_seconds = 45.75 } },
	}
	for _, eventInput in firstLoopEvents do
		check(AnalyticsEventValidator.validate({
			name = eventInput.name,
			version = 1,
			timestamp = 2000,
			userId = 123,
			sessionId = SESSION_ID,
			buildVersion = "test",
			properties = eventInput.properties,
		}).ok, string.format("first-loop event %s should match its bounded dictionary", eventInput.name))
	end
	local brokenDispatcher = AnalyticsDispatcher.new(function() error("sink unavailable") end, function() return 2000 end)
	check(brokenDispatcher:dispatch({
		name = "session_started",
		version = 1,
		sessionId = SESSION_ID,
		properties = { is_new_player = false },
	}).code == ErrorCodes.INTERNAL_FAILURE, "analytics sink error must be contained")

	-- Persistence abstraction remains memory-only and feature-locked
	local memory = MemoryPersistenceAdapter.new()
	check(PersistenceContract.validateAdapter(memory).ok, "memory adapter must satisfy persistence boundary")
	check(not PersistenceContract.validateAdapter({ load = function() end }).ok, "incomplete adapter must fail contract")
	check(memory:acquireSession(profile.profileId, SESSION_ID).ok, "development session lock should succeed")
	check(memory:acquireSession(profile.profileId, SESSION_ID_2).code == ErrorCodes.CONFLICT, "second session owner must conflict")
	check(memory:save(profile, SESSION_ID_2).code == ErrorCodes.UNAUTHORIZED, "wrong session cannot save profile")
	check(memory:save(profile, SESSION_ID).ok, "validated profile should save through owned session")
	local loaded = memory:load(profile.profileId, SESSION_ID)
	check(loaded.ok and loaded.value.userId == 123, "saved profile should load through abstraction")
	loaded.value.settings.musicVolume = 0
	check(memory:load(profile.profileId, SESSION_ID).value.settings.musicVolume == 0.7, "adapter must isolate returned data")
	check(memory:releaseSession(profile.profileId, SESSION_ID_2).code == ErrorCodes.UNAUTHORIZED, "wrong session cannot release lock")
	check(memory:releaseSession(profile.profileId, SESSION_ID).ok, "session owner can release lock")

	-- Structured error taxonomy and client-safe logging
	check(ErrorCodes.isKnown(ErrorCodes.VALIDATION_FAILED), "validation taxonomy code must be known")
	check(ErrorCodes.isKnown(ErrorCodes.PERSISTENCE_UNAVAILABLE), "persistence taxonomy code must be known")
	local loggedRecords = {}
	local logger = StructuredLogger.new(function(record) table.insert(loggedRecords, record) end)
	local logged = logger:write("warn", ErrorCodes.CONFLICT, "operation conflict", {
		operationId = OPERATION_ID,
		internalTable = { secret = true },
	})
	check(logged.ok and #loggedRecords == 1, "structured log should reach sink")
	check(logged.value.context.internalTable == nil, "structured log must remove unsafe context")
	local clientFailure = StructuredLogger.toClientFailure({
		ok = false,
		code = ErrorCodes.INTERNAL_FAILURE,
		messageKey = "error.internal",
		internal = "secret stack",
	})
	check(clientFailure.internal == nil and clientFailure.code == ErrorCodes.INTERNAL_FAILURE, "client failure must omit internal detail")
	check(not logger:write("debug", ErrorCodes.CONFLICT, "not allowed", {}).ok, "unknown log level must fail")

	return checks
end

return table.freeze(PhaseZeroContractTest)
