--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local MemoryPersistenceAdapter = require(script.Parent.Parent.Adapters.MemoryPersistenceAdapter)
local PersistenceContract = require(script.Parent.Parent.Adapters.PersistenceContract)
local PartRecordMigrations = require(script.Parent.Parent.Migrations.PartRecordMigrations)
local VehicleRecordMigrations = require(script.Parent.Parent.Migrations.VehicleRecordMigrations)
local PlayerProfileFactory = require(script.Parent.Parent.Domain.PlayerProfileFactory)
local IdService = require(script.Parent.Parent.Services.IdService)
local PartInstanceService = require(script.Parent.Parent.Services.PartInstanceService)
local SchemaMigrationService = require(script.Parent.Parent.Services.SchemaMigrationService)
local TransactionBoundary = require(script.Parent.Parent.Services.TransactionBoundary)
local VehicleInstanceService = require(script.Parent.Parent.Services.VehicleInstanceService)

local BuildConfig = require(Shared.Config.BuildConfig)
local FeatureFlags = require(Shared.Config.FeatureFlags)
local ContentRegistry = require(Shared.Definitions.ContentRegistry)
local TransactionTypes = require(Shared.Types.TransactionTypes)
local DeterministicRng = require(Shared.Util.DeterministicRng)
local ErrorCodes = require(Shared.Util.ErrorCodes)
local Id = require(Shared.Util.Id)
local Result = require(Shared.Util.Result)
local ContentRegistryValidator = require(Shared.Validation.ContentRegistryValidator)
local PartDefinitionValidator = require(Shared.Validation.PartDefinitionValidator)
local PartRecordValidator = require(Shared.Validation.PartRecordValidator)
local TransactionValidator = require(Shared.Validation.TransactionValidator)
local VehicleDefinitionValidator = require(Shared.Validation.VehicleDefinitionValidator)
local VehicleRecordValidator = require(Shared.Validation.VehicleRecordValidator)

local MasterFoundationTest = {}

local SESSION_ID = "session_88888888-8888-4888-8888-888888888888"
local SESSION_ID_2 = "session_88888888-8888-4888-8888-888888888889"
local OPERATION_ID = "op_99999999-9999-4999-8999-999999999999"
local OPERATION_ID_2 = "op_99999999-9999-4999-8999-999999999998"
local VEHICLE_ID = "veh_aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa"
local PART_ID = "part_bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb"
local HISTORY_ID = "history_cccccccc-cccc-4ccc-8ccc-cccccccccccc"

local function copy(value: any): any
	if type(value) ~= "table" then return value end
	local result = {}
	for key, child in value do result[copy(key)] = copy(child) end
	return result
end

local function vehicleInput(ownerUserId: number, state: string?)
	return {
		seed = 12345,
		timestamp = 1000,
		ownerUserId = ownerUserId,
		state = state or "Candidate",
		sourceDefinitionId = "starter_yard_source",
		sourceRegionDefinitionId = "starter_region",
		trimDefinitionId = "ironclad_mule_utility_trim",
		productionYear = 1982,
		condition = {
			structural = 0.41,
			exterior = 0.35,
			interior = 0.52,
			powertrain = 0.47,
			running_gear = 0.44,
			electrical = 0.38,
		},
		mileage = 145000,
		originality = 0.82,
		originalColorDefinitionId = "oxide_red",
		matchingNumbersPotential = true,
		estimatedMinimum = 800,
		estimatedMaximum = 1800,
		provenanceTagDefinitionIds = { generated_wreck = true },
	}
end

local function partInput(ownerUserId: number, vehicleId: string, vehicleSerial: string, instanceKey: string)
	return {
		seed = 54321,
		instanceKey = instanceKey,
		timestamp = 1000,
		ownerUserId = ownerUserId,
		originalFloat = 0.001821,
		mechanicalHealth = 0.27,
		originalityType = "FactoryOriginal",
		matchingNumbers = true,
		originalVehicleId = vehicleId,
		originalVehicleSerial = vehicleSerial,
		location = {
			state = "Installed",
			ownerUserId = ownerUserId,
			vehicleId = vehicleId,
			slotDefinitionId = "engine_slot",
		},
		provenanceTagDefinitionIds = { generated_part = true },
	}
end

local function legacyVehicle()
	return {
		schemaVersion = 1,
		uid = VEHICLE_ID,
		definitionId = "ironclad_mule_01",
		contentVersion = 3,
		generationSeed = 12345,
		state = "Stored",
		ownerUserId = 123,
		configuration = { trimDefinitionId = "ironclad_mule_utility_trim", optionDefinitionIds = {} },
		acquisition = { sourceDefinitionId = "starter_yard_source", acquiredAt = 1000, operationId = OPERATION_ID },
		condition = { structural = 0.4, powertrain = 0.5, interior = 0.45 },
		mileage = 145000,
		originality = 0.8,
		installedPartIds = {},
		discoveries = { revealedTraitDefinitionIds = {} },
		restoration = { completedRepairDefinitionIds = {} },
		customization = { appliedDefinitionIds = {} },
		valuation = { currencyDefinitionId = "cash", estimatedMinimum = 800, estimatedMaximum = 1800, valuedAt = 1000 },
		provenance = { tagDefinitionIds = { legacy_record = true }, historyEventIds = { HISTORY_ID } },
		createdAt = 1000,
		updatedAt = 1000,
	}
end

local function legacyPart()
	return {
		schemaVersion = 1,
		uid = PART_ID,
		definitionId = "ironclad_mule_engine_block_01",
		contentVersion = 1,
		categoryDefinitionId = "engine",
		condition = 0.65,
		wear = 0.35,
		configurationDefinitionId = nil,
		originalVehicleId = VEHICLE_ID,
		compatibleVehicleDefinitionIds = { ironclad_mule_01 = true },
		value = { currencyDefinitionId = "cash", baseAmount = 700, lastEstimatedAmount = 600 },
		location = { state = "Installed", ownerUserId = 123, vehicleId = VEHICLE_ID, slotDefinitionId = "engine_slot" },
		createdAt = 1000,
		updatedAt = 1000,
	}
end

local function transactionRequest(operationId: string, vehicleId: string?)
	return {
		operationId = operationId,
		transactionDefinitionId = "foundation_transaction",
		intentDefinitionId = "foundation_test_intent",
		actorUserId = 123,
		createdAt = 1000,
		payload = { vehicleId = vehicleId or VEHICLE_ID },
	}
end

function MasterFoundationTest.run(): number
	local checks = 0
	local function check(condition: boolean, message: string)
		if not condition then error(message, 2) end
		checks += 1
	end

	-- Controlled master-foundation scope.
	check(
		BuildConfig.BuildVersion == "0.3.0-master-foundation"
			or BuildConfig.BuildVersion == "0.4.0-phase-2-wreck-pools"
			or BuildConfig.BuildVersion == "0.4.1-collector-discovery-foundation"
			or BuildConfig.BuildVersion == "0.4.2-provenance-ledger-foundation"
			or BuildConfig.BuildVersion == "0.4.3-atomic-custody-foundation"
			or BuildConfig.BuildVersion == "0.4.4-part-removal-foundation"
			or BuildConfig.BuildVersion == "0.5.0-phase-3-crane-vertical-slice"
			or BuildConfig.BuildVersion == "0.5.1-recovery-discovery-integration"
			or BuildConfig.BuildVersion == "0.5.2-recovery-discovery-part-removal"
			or BuildConfig.BuildVersion == "0.5.3-crane-recovery-loop-adapter",
		"master foundation must remain on an approved descendant build"
	)
	check(BuildConfig.SchemaVersion == 2 and BuildConfig.ContentVersion >= 3, "schema and content versions must be independent")
	check(FeatureFlags.FoundationArchitecture, "foundation architecture must be enabled")
	check(not FeatureFlags.CoreDomainPrototype and (not FeatureFlags.RemoteEndpoints or (BuildConfig.Phase == 3 and FeatureFlags.CraneRecoveryVerticalSlice)), "superseded prototype must remain disabled and remotes require approved Phase 3 scope")
	check(not FeatureFlags.Persistence and not FeatureFlags.Monetization, "real persistence and commerce must remain disabled")

	-- Definitions and cross-reference validation.
	local registryValidation = ContentRegistryValidator.validate(ContentRegistry)
	check(registryValidation.ok, "canonical content registry must validate")
	check(registryValidation.value.vehicleCount == 1, "foundation must contain one production vehicle family")
	check(registryValidation.value.partCount == 6, "foundation must contain six initial part definitions")
	local mule = ContentRegistry.vehicles.ironclad_mule_01
	check(VehicleDefinitionValidator.validate(mule).ok, "Ironclad Mule definition must validate")
	check(#mule.partSlots == 9 and #mule.conditionZoneDefinitionIds == 6, "vehicle definition must expose physical slots and correlated zones")
	check(mule.displayNameKey == "vehicle.ironclad_mule.name", "display text must be localization-keyed")
	local engine = ContentRegistry.parts.ironclad_mule_engine_block_01
	check(PartDefinitionValidator.validate(engine).ok, "engine definition must validate")
	check(engine.minFloat == 0 and engine.maxFloat == 0.92, "part-specific float limits must be data")
	check(engine.matchingNumbersEligible and engine.partSignificance == 1, "important serialized component metadata must be explicit")
	for _, definition in ContentRegistry.parts do check(PartDefinitionValidator.validate(definition).ok, "every part definition must validate") end
	local badFloatDefinition = copy(engine)
	badFloatDefinition.minFloat = 0.93
	check(not PartDefinitionValidator.validate(badFloatDefinition).ok, "impossible float range must fail")
	local negativeValueDefinition = copy(engine)
	negativeValueDefinition.baseValue = -1
	check(not PartDefinitionValidator.validate(negativeValueDefinition).ok, "negative part value must fail")
	local duplicateSlotVehicle = copy(mule)
	duplicateSlotVehicle.partSlots[2].slotDefinitionId = duplicateSlotVehicle.partSlots[1].slotDefinitionId
	check(not VehicleDefinitionValidator.validate(duplicateSlotVehicle).ok, "duplicate vehicle slots must fail")
	local brokenRegistry = copy(ContentRegistry)
	brokenRegistry.vehicles.ironclad_mule_01.partSlots[1].defaultPartDefinitionId = "missing_engine_definition"
	check(not ContentRegistryValidator.validate(brokenRegistry).ok, "missing part reference must fail registry validation")
	local categoryMismatch = copy(ContentRegistry)
	categoryMismatch.vehicles.ironclad_mule_01.partSlots[1].categoryDefinitionId = "interior"
	check(not ContentRegistryValidator.validate(categoryMismatch).ok, "vehicle-part category mismatch must fail")
	check(Id.isLocalizationKey("part.ironclad_mule.engine_block.name"), "localization key convention must validate")
	check(not Id.isLocalizationKey("Ironclad Mule"), "display text must not pass as localization key")

	-- Deterministic RNG and server identity architecture.
	local rngA = DeterministicRng.new(424242, "foundation")
	local rngB = DeterministicRng.new(424242, "foundation")
	local rngC = DeterministicRng.new(424242, "other_stream")
	for _ = 1, 20 do check(rngA:nextRaw() == rngB:nextRaw(), "same seed and stream must reproduce exactly") end
	check(rngA:getState() ~= rngC:getState(), "different streams must diverge")
	local boundedRng = DeterministicRng.new(7, "bounds")
	for _ = 1, 100 do
		local numberValue = boundedRng:nextNumber()
		local integerValue = boundedRng:nextInteger(4, 9)
		check(numberValue >= 0 and numberValue < 1, "normalized RNG output must be half-open")
		check(integerValue >= 4 and integerValue <= 9 and integerValue % 1 == 0, "integer RNG output must stay bounded")
	end
	local deterministicVehicleId = IdService.newDeterministicUniqueId("veh", 55, "test")
	check(Id.isUniqueId(deterministicVehicleId, "veh"), "deterministic vehicle ID must satisfy UUID contract")
	check(deterministicVehicleId == IdService.newDeterministicUniqueId("veh", 55, "test"), "deterministic ID must reproduce")
	check(deterministicVehicleId ~= IdService.newDeterministicUniqueId("veh", 55, "other"), "identity namespaces must isolate streams")
	check(Id.isUniqueId(IdService.newVehicleInstanceId(), "veh"), "authoritative random vehicle ID factory must validate")
	check(Id.isUniqueId(IdService.newPartInstanceId(), "part"), "authoritative random part ID factory must validate")
	local generatedIds = {}
	for seed = 1, 500 do
		local id = IdService.newDeterministicUniqueId("part", seed, "fixture")
		if generatedIds[id] then error("deterministic part IDs collided", 2) end
		generatedIds[id] = true
	end
	check(true, "500 deterministic IDs must remain unique")

	-- Vehicle and unique part instance systems.
	local vehicleA = VehicleInstanceService.create(mule, vehicleInput(123, "Stored"))
	local vehicleB = VehicleInstanceService.create(mule, vehicleInput(123, "Stored"))
	check(vehicleA.ok and vehicleB.ok, "valid vehicle input must create")
	check(VehicleRecordValidator.validate(vehicleA.value).ok, "created vehicle must satisfy schema v2")
	check(vehicleA.value.uid == vehicleB.value.uid and vehicleA.value.vehicleSerial == vehicleB.value.vehicleSerial, "vehicle identity must audit from seed/content")
	check(vehicleA.value.schemaVersion == 2 and vehicleA.value.contentVersion == mule.contentVersion, "vehicle schema/content versions must be distinct")
	check(vehicleA.value.vehicleHistorySeed ~= vehicleA.value.generationSeed, "history stream must be derived independently")
	check(vehicleA.value.matchingNumbersPotential, "server-generated matching-number potential must persist")
	local otherVehicleInput = vehicleInput(123, "Stored")
	otherVehicleInput.seed = 12346
	local vehicleC = VehicleInstanceService.create(mule, otherVehicleInput)
	check(vehicleC.ok and vehicleC.value.uid ~= vehicleA.value.uid, "different vehicle seeds must create unique instances")
	local invalidVehicleInput = vehicleInput(123, "Stored")
	invalidVehicleInput.productionYear = 1800
	check(not VehicleInstanceService.create(mule, invalidVehicleInput).ok, "out-of-definition production year must fail")
	local partA = PartInstanceService.create(engine, partInput(123, vehicleA.value.uid, vehicleA.value.vehicleSerial, "engine_slot"))
	local partB = PartInstanceService.create(engine, partInput(123, vehicleA.value.uid, vehicleA.value.vehicleSerial, "engine_slot"))
	check(partA.ok and partB.ok, "valid unique part input must create")
	check(partA.value.uid == partB.value.uid, "same part seed and instance key must reproduce for audit")
	check(partA.value.originalFloat == 0.001821, "exact permanent float precision must be retained")
	check(partA.value.mechanicalHealth == 0.27 and partA.value.restoration.state == "Untouched", "mechanical state must remain separate from collector float")
	check(partA.value.matchingNumbers and partA.value.originalVehicleSerial == vehicleA.value.vehicleSerial, "matching-number identity must bind to original vehicle")
	local secondPartInput = partInput(123, vehicleA.value.uid, vehicleA.value.vehicleSerial, "spare_engine")
	local secondPart = PartInstanceService.create(engine, secondPartInput)
	check(secondPart.ok and secondPart.value.uid ~= partA.value.uid, "identical definitions must remain unique physical items")
	local repairedPart = copy(partA.value)
	repairedPart.mechanicalHealth = 1
	repairedPart.restoration.state = "ProfessionallyRestored"
	repairedPart.restoration.visualQuality = 1
	repairedPart.updatedAt = 1100
	check(PartInstanceService.validateMutation(partA.value, repairedPart, engine).ok, "restoration may change function and visual state")
	check(repairedPart.originalFloat == partA.value.originalFloat, "restoration must preserve original float")
	local rerolledFloat = copy(repairedPart)
	rerolledFloat.originalFloat = 0.0001
	check(PartInstanceService.validateMutation(partA.value, rerolledFloat, engine).code == ErrorCodes.CONFLICT, "original float mutation must fail")
	local rerolledPattern = copy(repairedPart)
	rerolledPattern.wearPatternSeed += 1
	check(PartInstanceService.validateMutation(partA.value, rerolledPattern, engine).code == ErrorCodes.CONFLICT, "wear pattern mutation must fail")
	local belowDefinitionFloor = partInput(123, vehicleA.value.uid, vehicleA.value.vehicleSerial, "bad_float")
	belowDefinitionFloor.originalFloat = 0.01
	belowDefinitionFloor.matchingNumbers = false
	belowDefinitionFloor.location.slotDefinitionId = "starter_slot"
	check(not PartInstanceService.create(ContentRegistry.parts.ironclad_mule_starter_01, belowDefinitionFloor).ok, "part float below definition minimum must fail")
	local nonSerializedMatching = copy(ContentRegistry.parts.ironclad_mule_starter_01)
	local invalidMatchingInput = partInput(123, vehicleA.value.uid, vehicleA.value.vehicleSerial, "starter_slot")
	invalidMatchingInput.originalFloat = 0.1
	invalidMatchingInput.location.slotDefinitionId = "starter_slot"
	check(not PartInstanceService.create(nonSerializedMatching, invalidMatchingInput).ok, "ineligible part cannot claim matching numbers")

	-- Sequential schema migrations.
	local vehicleMigrator = SchemaMigrationService.new(2, VehicleRecordMigrations, VehicleRecordValidator.validate)
	local oldVehicle = legacyVehicle()
	local migratedVehicle = vehicleMigrator:migrate(oldVehicle)
	check(migratedVehicle.ok and migratedVehicle.value.schemaVersion == 2, "vehicle v1 must migrate sequentially to v2")
	check(oldVehicle.schemaVersion == 1 and oldVehicle.vehicleSerial == nil, "migration must not mutate serialized input")
	check(migratedVehicle.value.vehicleHistorySeed ~= nil and migratedVehicle.value.colors ~= nil, "vehicle migration must add deterministic defaults")
	check(VehicleRecordValidator.validate(migratedVehicle.value).ok, "migrated vehicle must validate")
	local partMigrator = SchemaMigrationService.new(2, PartRecordMigrations, PartRecordValidator.validate)
	local oldPart = legacyPart()
	local migratedPart = partMigrator:migrate(oldPart)
	check(migratedPart.ok and migratedPart.value.schemaVersion == 2, "part v1 must migrate sequentially to v2")
	check(oldPart.wear == 0.35 and oldPart.originalFloat == nil, "part migration must preserve source fixture")
	check(migratedPart.value.originalFloat == 0.35 and migratedPart.value.mechanicalHealth == 0.65, "migration must preserve collector and functional inputs separately")
	check(PartRecordValidator.validateAgainstDefinition(migratedPart.value, engine).ok, "migrated part must satisfy definition bounds")
	local futureVehicle = copy(migratedVehicle.value)
	futureVehicle.schemaVersion = 3
	check(vehicleMigrator:migrate(futureVehicle).code == ErrorCodes.SCHEMA_UNSUPPORTED, "future vehicle schema must quarantine safely")
	local missingStepMigrator = SchemaMigrationService.new(3, VehicleRecordMigrations, VehicleRecordValidator.validate)
	check(missingStepMigrator:migrate(legacyVehicle()).code == ErrorCodes.MIGRATION_REQUIRED, "missing sequential migration must fail explicitly")

	-- Idempotent and concurrent-safe transaction boundary.
	local handlerCalls = 0
	local clockValue = 2000
	local boundary = TransactionBoundary.new({ clock = function() clockValue += 1 return clockValue end })
	local request = transactionRequest(OPERATION_ID)
	local committed = boundary:execute(request, { authorize = function() return true end }, function()
		handlerCalls += 1
		return Result.ok({ settlement = "committed" })
	end)
	check(committed.ok and handlerCalls == 1, "authorized transaction must commit once")
	local replay = boundary:execute(request, nil, function() error("replay must not execute") end)
	check(replay.ok and replay.replayed and handlerCalls == 1, "identical retry must return cached outcome")
	local committedRecord = boundary:getRecord(OPERATION_ID)
	check(committedRecord.ok and committedRecord.value.status == TransactionTypes.Statuses.Committed, "committed transaction record must be queryable")
	check(TransactionValidator.validateRecord(committedRecord.value).ok, "committed transaction log must validate")
	local reusedRequest = transactionRequest(OPERATION_ID, "veh_dddddddd-dddd-4ddd-8ddd-dddddddddddd")
	check(boundary:execute(reusedRequest, nil, function() return Result.ok(true) end).code == ErrorCodes.CONFLICT, "operation ID reuse with different payload must fail")
	local rejectedBoundary = TransactionBoundary.new({ clock = function() return 3000 end })
	local rejected = rejectedBoundary:execute(transactionRequest(OPERATION_ID_2), { authorize = function() return false end }, function() return Result.ok(true) end)
	check(rejected.code == ErrorCodes.UNAUTHORIZED, "unauthorized transaction must reject")
	local rejectedReplay = rejectedBoundary:execute(transactionRequest(OPERATION_ID_2), nil, function() return Result.ok(true) end)
	check(rejectedReplay.code == ErrorCodes.UNAUTHORIZED and rejectedReplay.replayed, "rejected result must replay consistently")
	local concurrentResult = nil
	local concurrentBoundary: any = nil
	local firstRecord = true
	local concurrentRequest = transactionRequest("op_99999999-9999-4999-8999-999999999997")
	concurrentBoundary = TransactionBoundary.new({
		clock = function() return 4000 end,
		onRecord = function(record)
			if firstRecord and record.status == TransactionTypes.Statuses.Pending then
				firstRecord = false
				concurrentResult = concurrentBoundary:execute(concurrentRequest, nil, function() return Result.ok(true) end)
			end
		end,
	})
	local concurrentCommitted = concurrentBoundary:execute(concurrentRequest, nil, function() return Result.ok(true) end)
	check(concurrentCommitted.ok and concurrentResult.code == ErrorCodes.CONFLICT, "in-flight duplicate transaction must not run concurrently")
	local badBalanceRecord = copy(committedRecord.value)
	badBalanceRecord.currencyDefinitionId = "cash"
	badBalanceRecord.delta = -100
	badBalanceRecord.balanceBefore = 1000
	badBalanceRecord.balanceAfter = 950
	check(not TransactionValidator.validateRecord(badBalanceRecord).ok, "impossible transaction balance arithmetic must fail")

	-- Persistence interfaces remain memory-only, session-owned, and migration-ready.
	local persistence = MemoryPersistenceAdapter.new()
	check(PersistenceContract.validateAdapter(persistence).ok, "memory adapter must implement the complete foundation interface")
	check(not PersistenceContract.validateAdapter({ acquireSession = function() end }).ok, "partial persistence adapter must fail")
	check(persistence:acquireSession("profile_123", SESSION_ID, 100).ok, "session lock must acquire")
	check(persistence:acquireSession("profile_123", SESSION_ID_2, 100).code == ErrorCodes.CONFLICT, "second session must not take an active lock")
	check(persistence:heartbeatSession("profile_123", SESSION_ID, 110).ok, "session owner must heartbeat")
	check(persistence:heartbeatSession("profile_123", SESSION_ID, 109).code == ErrorCodes.CONFLICT, "stale heartbeat must fail")
	local profile = PlayerProfileFactory.create(123, 1000)
	check(persistence:save(profile, SESSION_ID).ok, "owned profile must save")
	local storedVehicle = copy(vehicleA.value)
	storedVehicle.state = "Stored"
	storedVehicle.ownerUserId = 123
	check(persistence:saveVehicle("profile_123", storedVehicle, SESSION_ID).ok, "owned vehicle must save separately")
	local loadedVehicle = persistence:loadVehicle("profile_123", storedVehicle.uid, SESSION_ID)
	check(loadedVehicle.ok and loadedVehicle.value.uid == storedVehicle.uid, "vehicle must load through record interface")
	loadedVehicle.value.mileage = 0
	check(persistence:loadVehicle("profile_123", storedVehicle.uid, SESSION_ID).value.mileage == 145000, "vehicle load must isolate memory")
	local wrongOwnerVehicle = copy(storedVehicle)
	wrongOwnerVehicle.ownerUserId = 456
	check(persistence:saveVehicle("profile_123", wrongOwnerVehicle, SESSION_ID).code == ErrorCodes.UNAUTHORIZED, "profile cannot save another owner's vehicle")
	check(persistence:savePart("profile_123", partA.value, SESSION_ID).ok, "owned unique part must save separately")
	local loadedPart = persistence:loadPart("profile_123", partA.value.uid, SESSION_ID)
	check(loadedPart.ok and loadedPart.value.originalFloat == 0.001821, "float precision must survive persistence round trip")
	local persistenceFloatTamper = copy(partA.value)
	persistenceFloatTamper.originalFloat = 0.000001
	check(persistence:savePart("profile_123", persistenceFloatTamper, SESSION_ID).code == ErrorCodes.CONFLICT, "persistence boundary must reject permanent float mutation")
	check(persistence:loadPart("profile_123", partA.value.uid, SESSION_ID).value.originalFloat == 0.001821, "rejected float mutation must not alter stored record")
	local transactionStoreBoundary = TransactionBoundary.new({
		clock = function() return 5000 end,
		onRecord = function(record)
			local saved = persistence:appendTransaction("profile_123", record, SESSION_ID)
			if not saved.ok then error(saved.code) end
		end,
	})
	local storedTransaction = transactionStoreBoundary:execute(transactionRequest("op_99999999-9999-4999-8999-999999999996"), nil, function() return Result.ok(true) end)
	check(storedTransaction.ok, "transaction boundary must persist pending and committed records")
	local loadedTransaction = persistence:getTransaction("profile_123", "op_99999999-9999-4999-8999-999999999996", SESSION_ID)
	check(loadedTransaction.ok and loadedTransaction.value.status == TransactionTypes.Statuses.Committed, "committed transaction must be recoverable")
	check(persistence:loadVehicle("profile_123", storedVehicle.uid, SESSION_ID_2).code == ErrorCodes.UNAUTHORIZED, "non-owner session cannot load records")
	check(persistence:releaseSession("profile_123", SESSION_ID).ok, "session owner must release lock")
	check(persistence:load("profile_123", SESSION_ID).code == ErrorCodes.UNAUTHORIZED, "released session cannot read profile")

	return checks
end

return table.freeze(MasterFoundationTest)
