--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local IroncladMule = require(Shared.Definitions.IroncladMule)
local ErrorCodes = require(Shared.Util.ErrorCodes)
local Id = require(Shared.Util.Id)
local Result = require(Shared.Util.Result)
local VehicleTypes = require(Shared.Types.VehicleTypes)
local PlayerProfileValidator = require(Shared.Validation.PlayerProfileValidator)
local VehicleRecordValidator = require(Shared.Validation.VehicleRecordValidator)

local PlayerProfileFactory = require(script.Parent.Parent.Domain.PlayerProfileFactory)
local WreckGenerator = require(script.Parent.Parent.Domain.WreckGenerator)
local TransactionBoundary = require(script.Parent.TransactionBoundary)

local CoreLoopService = {}
CoreLoopService.__index = CoreLoopService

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

function CoreLoopService.new(options: any)
	assert(type(options) == "table", "options required")
	assert(options.persistenceAdapter ~= nil, "persistence adapter required")
	assert(options.vehicleRepository ~= nil, "vehicle repository required")
	local self = setmetatable({}, CoreLoopService)
	self._persistence = options.persistenceAdapter
	self._vehicles = options.vehicleRepository
	self._analytics = options.analyticsDispatcher
	self._clock = options.clock or os.time
	self._startingCash = options.startingCash or IroncladMule.StartingCash
	self._sessions = {}
	self._candidates = {}
	self._transactions = TransactionBoundary.new()
	return self
end

function CoreLoopService:_session(userId: number)
	return self._sessions[userId]
end

function CoreLoopService:_track(userId: number, eventName: string, properties: any)
	local session = self:_session(userId)
	if self._analytics == nil or session == nil then
		return
	end
	self._analytics:dispatch({
		name = eventName,
		version = 1,
		userId = userId,
		sessionId = session.sessionId,
		properties = properties,
	})
end

function CoreLoopService:beginSession(userId: number, sessionId: string)
	if userId <= 0 or userId % 1 ~= 0 or not Id.isSessionId(sessionId) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.prototype.session")
	end
	if self._sessions[userId] ~= nil then
		return Result.err(ErrorCodes.CONFLICT, "error.prototype.session_exists")
	end

	local timestamp = self._clock()
	local profileId = "profile_" .. tostring(userId)
	local acquired = self._persistence:acquireSession(profileId, sessionId)
	if not acquired.ok then
		return acquired
	end
	local loaded = self._persistence:load(profileId, sessionId)
	if not loaded.ok then
		self._persistence:releaseSession(profileId, sessionId)
		return loaded
	end
	local isNewPlayer = loaded.value == nil
	local profile = loaded.value or PlayerProfileFactory.create(userId, timestamp)
	if isNewPlayer then
		profile.currencies.cash = self._startingCash
	end
	profile.lastJoinAt = timestamp
	profile.updatedAt = timestamp
	local saved = self._persistence:save(profile, sessionId)
	if not saved.ok then
		self._persistence:releaseSession(profileId, sessionId)
		return saved
	end

	self._sessions[userId] = { sessionId = sessionId, profile = profile }
	self:_track(userId, "session_started", {
		is_new_player = isNewPlayer,
		entry_point = "core_loop_prototype",
	})
	return Result.ok(copy(profile))
end

function CoreLoopService:endSession(userId: number)
	local session = self:_session(userId)
	if session == nil then
		return Result.err(ErrorCodes.NOT_FOUND, "error.prototype.session_missing")
	end
	local released = self._persistence:releaseSession(session.profile.profileId, session.sessionId)
	if released.ok then
		self._sessions[userId] = nil
		self._candidates[userId] = nil
	end
	return released
end

function CoreLoopService:getProfile(userId: number)
	local session = self:_session(userId)
	if session == nil then
		return Result.err(ErrorCodes.NOT_FOUND, "error.prototype.session_missing")
	end
	return Result.ok(copy(session.profile))
end

function CoreLoopService:getVehicle(vehicleId: string)
	return self._vehicles:load(vehicleId)
end

function CoreLoopService:generateWreck(userId: number, seed: number)
	local session = self:_session(userId)
	if session == nil then
		return Result.err(ErrorCodes.UNAUTHORIZED, "error.prototype.session_missing")
	end
	local existing = self._candidates[userId]
	if existing ~= nil and not existing.acquired then
		return Result.err(ErrorCodes.CONFLICT, "error.prototype.candidate_active")
	end

	local generated = WreckGenerator.generate(seed, self._clock())
	if not generated.ok then
		return generated
	end
	local candidate = {
		vehicleId = generated.value.record.uid,
		askingPrice = generated.value.askingPrice,
		faultDefinitionId = generated.value.faultDefinitionId,
		positiveTraitDefinitionId = generated.value.positiveTraitDefinitionId,
		discovered = false,
		inspected = false,
		acquired = false,
	}
	local saved = self._vehicles:save(generated.value.record)
	if not saved.ok then
		return saved
	end
	self._candidates[userId] = candidate
	self:_track(userId, "vehicle_spawned", {
		vehicle_id = candidate.vehicleId,
		vehicle_definition_id = IroncladMule.DefinitionId,
		source_definition_id = IroncladMule.SourceDefinitionId,
	})
	return Result.ok({
		vehicleId = candidate.vehicleId,
		vehicleDefinitionId = IroncladMule.DefinitionId,
		askingPrice = candidate.askingPrice,
	})
end

function CoreLoopService:_candidate(userId: number, vehicleId: string)
	local candidate = self._candidates[userId]
	if candidate == nil or candidate.vehicleId ~= vehicleId then
		return nil
	end
	return candidate
end

function CoreLoopService:discover(userId: number, vehicleId: string)
	local session = self:_session(userId)
	local candidate = self:_candidate(userId, vehicleId)
	if session == nil or candidate == nil then
		return Result.err(ErrorCodes.UNAUTHORIZED, "error.prototype.candidate_owner")
	end
	if candidate.acquired then
		return Result.err(ErrorCodes.INVALID_STATE, "error.prototype.already_acquired")
	end
	if not candidate.discovered then
		candidate.discovered = true
		session.profile.collection.discoveredDefinitionIds[IroncladMule.DefinitionId] = true
		session.profile.updatedAt = self._clock()
		local saved = self._persistence:save(session.profile, session.sessionId)
		if not saved.ok then
			candidate.discovered = false
			return saved
		end
		self:_track(userId, "vehicle_discovered", {
			vehicle_id = vehicleId,
			vehicle_definition_id = IroncladMule.DefinitionId,
			source_definition_id = IroncladMule.SourceDefinitionId,
		})
	end
	return Result.ok({ vehicleId = vehicleId, discovered = true })
end

function CoreLoopService:_inspectionView(candidate: any, record: any)
	return {
		vehicleId = candidate.vehicleId,
		faultDefinitionId = candidate.faultDefinitionId,
		positiveTraitDefinitionId = candidate.positiveTraitDefinitionId,
		condition = copy(record.condition),
		estimatedMinimum = record.valuation.estimatedMinimum,
		estimatedMaximum = record.valuation.estimatedMaximum,
		askingPrice = candidate.askingPrice,
	}
end

function CoreLoopService:inspect(userId: number, vehicleId: string)
	local candidate = self:_candidate(userId, vehicleId)
	if self:_session(userId) == nil or candidate == nil then
		return Result.err(ErrorCodes.UNAUTHORIZED, "error.prototype.candidate_owner")
	end
	if not candidate.discovered or candidate.acquired then
		return Result.err(ErrorCodes.INVALID_STATE, "error.prototype.inspect_state")
	end
	local loaded = self._vehicles:load(vehicleId)
	if not loaded.ok then
		return loaded
	end
	local record = loaded.value
	if not candidate.inspected then
		self:_track(userId, "vehicle_inspection_started", {
			vehicle_id = vehicleId,
			vehicle_definition_id = IroncladMule.DefinitionId,
			discovery_age_seconds = 0,
		})
		candidate.inspected = true
		record.discoveries.revealedTraitDefinitionIds[candidate.faultDefinitionId] = true
		record.discoveries.revealedTraitDefinitionIds[candidate.positiveTraitDefinitionId] = true
		record.valuation.estimatedMinimum = 1050
		record.valuation.estimatedMaximum = 1650
		record.valuation.valuedAt = self._clock()
		record.updatedAt = self._clock()
		local saved = self._vehicles:save(record)
		if not saved.ok then
			candidate.inspected = false
			return saved
		end
		self:_track(userId, "vehicle_inspection_completed", {
			vehicle_id = vehicleId,
			vehicle_definition_id = IroncladMule.DefinitionId,
			duration_seconds = 0,
			revealed_trait_count = 2,
		})
	end
	return Result.ok(self:_inspectionView(candidate, record))
end

function CoreLoopService:evaluateAcquisition(userId: number, vehicleId: string)
	local session = self:_session(userId)
	local candidate = self:_candidate(userId, vehicleId)
	if session == nil or candidate == nil then
		return Result.err(ErrorCodes.UNAUTHORIZED, "error.prototype.candidate_owner")
	end
	if not candidate.inspected or candidate.acquired then
		return Result.err(ErrorCodes.INVALID_STATE, "error.prototype.decision_state")
	end
	local loaded = self._vehicles:load(vehicleId)
	if not loaded.ok then
		return loaded
	end
	local hasCapacity = #session.profile.vehicleIds < IroncladMule.VehicleCapacity
	local hasCash = session.profile.currencies.cash >= candidate.askingPrice
	local correctState = loaded.value.state == "Candidate"
	return Result.ok({
		canAcquire = hasCapacity and hasCash and correctState,
		hasCapacity = hasCapacity,
		hasCash = hasCash,
		priceAmount = candidate.askingPrice,
		currencyDefinitionId = "cash",
		cashBalance = session.profile.currencies.cash,
		remainingCash = session.profile.currencies.cash - candidate.askingPrice,
	})
end

function CoreLoopService:acquire(userId: number, vehicleId: string, operationId: string)
	local session = self:_session(userId)
	local candidate = self:_candidate(userId, vehicleId)
	if session == nil or candidate == nil then
		return Result.err(ErrorCodes.UNAUTHORIZED, "error.prototype.candidate_owner")
	end
	self:_track(userId, "vehicle_acquisition_attempted", {
		vehicle_id = vehicleId,
		vehicle_definition_id = IroncladMule.DefinitionId,
		acquisition_method_definition_id = "cash_purchase",
		price_amount = candidate.askingPrice,
		currency_definition_id = "cash",
	})

	local request = {
		operationId = operationId,
		transactionDefinitionId = "vehicle_purchase",
		intentDefinitionId = "request_purchase_vehicle",
		actorUserId = userId,
		createdAt = self._clock(),
		payload = { vehicleId = vehicleId },
	}
	local result = self._transactions:execute(request, {
		authorize = function()
			return self:_candidate(userId, vehicleId) == candidate
		end,
		validatePreconditions = function()
			local decision = self:evaluateAcquisition(userId, vehicleId)
			return decision.ok and decision.value.canAcquire
		end,
	}, function()
		local loaded = self._vehicles:load(vehicleId)
		if not loaded.ok then
			return loaded
		end
		local record = loaded.value
		local profile = copy(session.profile)
		local firstVehicle = #profile.vehicleIds == 0
		local stateChanges = {}
		local function transition(toState: string): boolean
			if not VehicleTypes.canTransition(record.state, toState) then
				return false
			end
			table.insert(stateChanges, { fromState = record.state, toState = toState })
			record.state = toState
			return true
		end

		if not transition("Reserved") or not transition("Acquired") then
			return Result.err(ErrorCodes.INVALID_STATE, "error.prototype.acquire_transition")
		end
		record.ownerUserId = userId
		record.acquisition.acquiredAt = self._clock()
		record.acquisition.operationId = operationId
		if not transition("InTransit") or not transition("Stored") then
			return Result.err(ErrorCodes.INVALID_STATE, "error.prototype.storage_transition")
		end
		record.updatedAt = self._clock()
		profile.currencies.cash -= candidate.askingPrice
		table.insert(profile.vehicleIds, vehicleId)
		if firstVehicle then
			profile.collection.milestoneDefinitionIds.first_vehicle_acquired = true
		end
		profile.updatedAt = self._clock()

		local vehicleValidation = VehicleRecordValidator.validate(record)
		local profileValidation = PlayerProfileValidator.validate(profile)
		if not vehicleValidation.ok then
			return vehicleValidation
		end
		if not profileValidation.ok then
			return profileValidation
		end
		local savedVehicle = self._vehicles:save(record)
		if not savedVehicle.ok then
			return savedVehicle
		end
		local savedProfile = self._persistence:save(profile, session.sessionId)
		if not savedProfile.ok then
			return savedProfile
		end

		session.profile = profile
		candidate.acquired = true
		for _, stateChange in stateChanges do
			self:_track(userId, "vehicle_state_changed", {
				vehicle_id = vehicleId,
				from_state = stateChange.fromState,
				to_state = stateChange.toState,
				operation_id = operationId,
			})
		end
		self:_track(userId, "vehicle_acquired", {
			vehicle_id = vehicleId,
			vehicle_definition_id = IroncladMule.DefinitionId,
			acquisition_method_definition_id = "cash_purchase",
			price_amount = candidate.askingPrice,
			currency_definition_id = "cash",
			operation_id = operationId,
		})
		if firstVehicle then
			self:_track(userId, "first_vehicle_acquired", {
				vehicle_id = vehicleId,
				vehicle_definition_id = IroncladMule.DefinitionId,
				elapsed_seconds = 0,
			})
		end
		return Result.ok({ profile = copy(profile), vehicle = copy(record) })
	end)

	if not result.ok then
		self:_track(userId, "vehicle_acquisition_rejected", {
			vehicle_id = vehicleId,
			vehicle_definition_id = IroncladMule.DefinitionId,
			reason_definition_id = string.lower(result.code),
		})
	end
	return result
end

return CoreLoopService
