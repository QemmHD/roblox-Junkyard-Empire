--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local AnalyticsDispatcher = require(script.Parent.Parent.Services.AnalyticsDispatcher)
local CoreLoopService = require(script.Parent.Parent.Services.CoreLoopService)
local WreckGenerator = require(script.Parent.Parent.Domain.WreckGenerator)
local MemoryPersistenceAdapter = require(script.Parent.Parent.Adapters.MemoryPersistenceAdapter)
local MemoryVehicleRepository = require(script.Parent.Parent.Adapters.MemoryVehicleRepository)

local BuildConfig = require(Shared.Config.BuildConfig)
local FeatureFlags = require(Shared.Config.FeatureFlags)
local ErrorCodes = require(Shared.Util.ErrorCodes)
local VehicleRecordValidator = require(Shared.Validation.VehicleRecordValidator)

local PhaseOneCoreLoopTest = {}

local SESSION_ID = "session_66666666-6666-4666-8666-666666666666"
local SESSION_ID_2 = "session_66666666-6666-4666-8666-666666666667"
local SESSION_ID_3 = "session_66666666-6666-4666-8666-666666666668"
local OPERATION_ID = "op_77777777-7777-4777-8777-777777777777"
local OPERATION_ID_2 = "op_77777777-7777-4777-8777-777777777778"

local function makeService(startingCash: number?)
	local events = {}
	local clockValue = 3000
	local function clock()
		clockValue += 1
		return clockValue
	end
	local persistence = MemoryPersistenceAdapter.new()
	local vehicles = MemoryVehicleRepository.new()
	local analytics = AnalyticsDispatcher.new(function(event)
		table.insert(events, event)
	end, clock)
	local service = CoreLoopService.new({
		persistenceAdapter = persistence,
		vehicleRepository = vehicles,
		analyticsDispatcher = analytics,
		clock = clock,
		startingCash = startingCash,
	})
	return service, persistence, vehicles, events
end

local function hasEvent(events: {any}, eventName: string): boolean
	for _, event in events do
		if event.name == eventName then return true end
	end
	return false
end

local function countEvent(events: {any}, eventName: string): number
	local count = 0
	for _, event in events do
		if event.name == eventName then count += 1 end
	end
	return count
end

function PhaseOneCoreLoopTest.run(): number
	local checks = 0
	local function check(condition: boolean, message: string)
		if not condition then error(message, 2) end
		checks += 1
	end

	check(BuildConfig.Phase >= 1 and BuildConfig.Phase <= 3, "build must preserve Phase 1 contracts")
	check(BuildConfig.SchemaVersion == 2, "foundation record schema version must be explicit")
	check(FeatureFlags.FoundationArchitecture, "master foundation flag must be enabled")
	check(not FeatureFlags.CoreDomainPrototype and not FeatureFlags.Inspection and not FeatureFlags.EconomyMutations, "superseded prototype runtime and deferred inspection/economy mutation must remain disabled")
	check((not FeatureFlags.RemoteEndpoints or (BuildConfig.Phase == 3 and FeatureFlags.CraneRecoveryVerticalSlice)) and not FeatureFlags.Persistence and not FeatureFlags.Monetization, "only the approved Phase 3 intent endpoint may be active; persistence and commerce remain disabled")

	local invalidGeneration = WreckGenerator.generate(-1, 1000)
	check(invalidGeneration.code == ErrorCodes.VALIDATION_FAILED, "negative wreck seed must fail")
	local generatedA = WreckGenerator.generate(12345, 1000)
	local generatedB = WreckGenerator.generate(12345, 1000)
	local generatedC = WreckGenerator.generate(12346, 1000)
	check(generatedA.ok and generatedB.ok and generatedC.ok, "bounded wreck seeds must generate")
	check(generatedA.value.record.uid == generatedB.value.record.uid, "same seed must produce stable vehicle identity")
	check(generatedA.value.record.uid ~= generatedC.value.record.uid, "different seed must produce different vehicle identity")
	check(generatedA.value.record.condition.structural == generatedB.value.record.condition.structural, "same seed must produce stable condition")
	check(generatedA.value.faultDefinitionId == generatedB.value.faultDefinitionId, "same seed must produce stable hidden fault")
	check(generatedA.value.positiveTraitDefinitionId == generatedB.value.positiveTraitDefinitionId, "same seed must produce stable positive trait")
	check(VehicleRecordValidator.validate(generatedA.value.record).ok, "generated wreck record must satisfy the approved contract")
	check(generatedA.value.record.state == "Candidate" and generatedA.value.record.ownerUserId == 1, "generated wreck must begin in system custody")
	local fixtureIds = {}
	local fixturesValid = true
	for seed = 1, 1000 do
		local fixture = WreckGenerator.generate(seed, 1000)
		if not fixture.ok
			or fixtureIds[fixture.value.record.uid]
			or not VehicleRecordValidator.validate(fixture.value.record).ok
			or fixture.value.askingPrice ~= 1200 then
			fixturesValid = false
			break
		end
		fixtureIds[fixture.value.record.uid] = true
	end
	check(fixturesValid, "1,000 generated fixtures must remain unique, valid, and inside acquisition bounds")

	local service, persistence, vehicles, events = makeService(nil)
	local started = service:beginSession(123, SESSION_ID)
	check(started.ok and started.value.currencies.cash == 2500, "prototype session must start with bounded development cash")
	check(service:beginSession(123, SESSION_ID).code == ErrorCodes.CONFLICT, "duplicate player session must fail")
	check(hasEvent(events, "session_started"), "session start must emit bounded analytics")

	local candidate = service:generateWreck(123, 54321)
	check(candidate.ok, "session must generate one candidate")
	check(candidate.value.faultDefinitionId == nil and candidate.value.positiveTraitDefinitionId == nil, "generation view must not leak hidden traits")
	check(vehicles:count() == 1, "vehicle repository must hold generated candidate")
	local candidateRecord = service:getVehicle(candidate.value.vehicleId)
	check(candidateRecord.ok and candidateRecord.value.state == "Candidate", "candidate record must be queryable")
	check(next(candidateRecord.value.discoveries.revealedTraitDefinitionIds) == nil, "hidden traits must begin unrevealed")
	check(service:inspect(123, candidate.value.vehicleId).code == ErrorCodes.INVALID_STATE, "inspection before discovery must fail")

	check(service:beginSession(456, SESSION_ID_2).ok, "second isolated development session must start")
	check(service:discover(456, candidate.value.vehicleId).code == ErrorCodes.UNAUTHORIZED, "another player cannot discover this candidate")

	local discovered = service:discover(123, candidate.value.vehicleId)
	check(discovered.ok and discovered.value.discovered, "owner session must discover candidate")
	check(service:discover(123, candidate.value.vehicleId).ok, "discovery must be idempotent")
	local discoveredProfile = service:getProfile(123)
	check(discoveredProfile.value.collection.discoveredDefinitionIds.ironclad_mule_01 == true, "discovery must update collection state")
	check(countEvent(events, "vehicle_discovered") == 1, "idempotent discovery must emit once")

	local inspected = service:inspect(123, candidate.value.vehicleId)
	check(inspected.ok, "discovered candidate must inspect")
	check(inspected.value.faultDefinitionId ~= inspected.value.positiveTraitDefinitionId, "inspection must reveal distinct fault and positive trait")
	local inspectedAgain = service:inspect(123, candidate.value.vehicleId)
	check(inspectedAgain.ok and inspectedAgain.value.faultDefinitionId == inspected.value.faultDefinitionId, "inspection cannot reroll hidden facts")
	check(countEvent(events, "vehicle_inspection_completed") == 1, "idempotent inspection must emit once")
	local inspectedRecord = service:getVehicle(candidate.value.vehicleId).value
	check(inspectedRecord.discoveries.revealedTraitDefinitionIds[inspected.value.faultDefinitionId] == true, "fault reveal must persist in vehicle state")
	check(inspectedRecord.discoveries.revealedTraitDefinitionIds[inspected.value.positiveTraitDefinitionId] == true, "positive reveal must persist in vehicle state")

	local decision = service:evaluateAcquisition(123, candidate.value.vehicleId)
	check(decision.ok and decision.value.canAcquire, "inspected affordable candidate must be acquirable")
	check(decision.value.priceAmount == 1200 and decision.value.remainingCash == 1300, "decision must expose server-resolved bounded price")
	check(service:acquire(123, candidate.value.vehicleId, "bad_operation").code == ErrorCodes.VALIDATION_FAILED, "malformed acquisition operation must fail")
	check(service:getVehicle(candidate.value.vehicleId).value.state == "Candidate", "failed acquisition must not mutate vehicle state")

	local acquired = service:acquire(123, candidate.value.vehicleId, OPERATION_ID)
	check(acquired.ok, "valid acquisition must succeed")
	check(acquired.value.vehicle.state == "Stored" and acquired.value.vehicle.ownerUserId == 123, "acquired wreck must settle into owned Stored state")
	check(acquired.value.vehicle.acquisition.operationId == OPERATION_ID, "vehicle must retain acquisition operation identity")
	check(acquired.value.profile.currencies.cash == 1300, "acquisition must charge exactly once")
	check(#acquired.value.profile.vehicleIds == 1 and acquired.value.profile.vehicleIds[1] == candidate.value.vehicleId, "profile must own acquired vehicle reference")
	check(acquired.value.profile.collection.milestoneDefinitionIds.first_vehicle_acquired == true, "first acquisition milestone must persist")
	local persistedProfile = persistence:load("profile_123", SESSION_ID)
	check(persistedProfile.ok and persistedProfile.value.vehicleIds[1] == candidate.value.vehicleId, "memory persistence abstraction must retain profile ownership")
	check(service:getVehicle(candidate.value.vehicleId).value.state == "Stored", "vehicle repository must retain final state")
	check(countEvent(events, "vehicle_state_changed") == 4, "canonical acquisition path must emit four state transitions")
	check(hasEvent(events, "vehicle_acquired") and hasEvent(events, "first_vehicle_acquired"), "successful acquisition analytics must complete")

	local replayedAcquisition = service:acquire(123, candidate.value.vehicleId, OPERATION_ID)
	check(replayedAcquisition.ok and replayedAcquisition.replayed == true, "replayed operation must return the original result without rerunning settlement")
	check(service:getProfile(123).value.currencies.cash == 1300, "replayed operation must not double-charge")
	check(service:acquire(123, candidate.value.vehicleId, OPERATION_ID_2).code == ErrorCodes.INVALID_STATE, "new operation cannot reacquire stored vehicle")

	local secondCandidate = service:generateWreck(123, 54322)
	check(secondCandidate.ok, "completed candidate may be replaced by next hunt candidate")
	check(service:discover(123, secondCandidate.value.vehicleId).ok and service:inspect(123, secondCandidate.value.vehicleId).ok, "second candidate may reach decision state")
	local capacityDecision = service:evaluateAcquisition(123, secondCandidate.value.vehicleId)
	check(capacityDecision.ok and not capacityDecision.value.canAcquire and not capacityDecision.value.hasCapacity, "one-slot prototype must reject second ownership")

	local poorService = makeService(500)
	check(poorService:beginSession(789, SESSION_ID_3).ok, "low-cash fixture must start")
	local poorCandidate = poorService:generateWreck(789, 999)
	check(poorCandidate.ok and poorService:discover(789, poorCandidate.value.vehicleId).ok and poorService:inspect(789, poorCandidate.value.vehicleId).ok, "low-cash fixture must reach decision")
	local poorDecision = poorService:evaluateAcquisition(789, poorCandidate.value.vehicleId)
	check(poorDecision.ok and not poorDecision.value.canAcquire and not poorDecision.value.hasCash, "server must reject unaffordable acquisition")
	check(poorService:acquire(789, poorCandidate.value.vehicleId, OPERATION_ID_2).code == ErrorCodes.INVALID_STATE, "unaffordable acquisition mutation must fail")
	check(poorService:getProfile(789).value.currencies.cash == 500, "rejected acquisition must not charge")

	check(service:endSession(456).ok, "isolated session must release")
	check(service:endSession(123).ok, "owner session must release")
	check(poorService:endSession(789).ok, "low-cash session must release")

	return checks
end

return table.freeze(PhaseOneCoreLoopTest)
