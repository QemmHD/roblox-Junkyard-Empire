--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local PhaseThreeConfig = require(Shared.Config.PhaseThreeConfig)
local RecoveryPresentationTypes = require(Shared.Types.RecoveryPresentationTypes)
local TransactionTypes = require(Shared.Types.TransactionTypes)
local DeepFreeze = require(Shared.Util.DeepFreeze)
local ErrorCodes = require(Shared.Util.ErrorCodes)
local Id = require(Shared.Util.Id)
local Result = require(Shared.Util.Result)
local ValueValidator = require(Shared.Validation.ValueValidator)

local AnalyticsDispatcher = require(script.Parent.AnalyticsDispatcher)
local RecoveryService = require(script.Parent.RecoveryService)
local RecoverySourceViewService = require(script.Parent.RecoverySourceViewService)
local TransactionBoundary = require(script.Parent.TransactionBoundary)
local IdService = require(script.Parent.IdService)

local RecoveryExperienceService = {}
RecoveryExperienceService.__index = RecoveryExperienceService

local function countArray(values: {any}): number
	return #values
end

local function rarityDefinitionId(tier: string): string
	return string.lower(tier)
end

local function visualFamilyForSeed(seed: number): any
	local index = (seed % #PhaseThreeConfig.VisualFamilies) + 1
	return PhaseThreeConfig.VisualFamilies[index]
end

local function validateExactFields(value: any, allowed: {[string]: boolean}): boolean
	if type(value) ~= "table" then return false end
	for key in value do
		if type(key) ~= "string" or not allowed[key] then return false end
	end
	return true
end

local function makePresentation(): any
	return {
		stage = RecoveryPresentationTypes.Stages.Idle,
		recoveryOperationId = nil,
		reducedMotion = false,
		skipRequested = false,
		startedAt = nil,
		revision = 0,
	}
end

function RecoveryExperienceService.new(options: any)
	assert(type(options) == "table", "options required")
	assert(type(options.poolRegistry) == "table" and type(options.contentRegistry) == "table", "registries required")
	assert(type(options.seedSource) == "function", "server seed source required")
	assert(options.recoveryPartLoopService == nil
		or (type(options.recoveryPartLoopService) == "table"
			and type(options.recoveryPartLoopService.registerCommittedRecovery) == "function"
			and type(options.recoveryPartLoopService.completeDelivery) == "function"), "recoveryPartLoopService must expose the connected loop")
	assert(options.recoveryPartLoopService == nil or options.onRecoveryPrepared == nil, "connected loop owns the recovery preparation gate")
	assert(options.deliveryOperationIdFactory == nil or type(options.deliveryOperationIdFactory) == "function", "deliveryOperationIdFactory must be a function")
	local self = setmetatable({}, RecoveryExperienceService)
	self._poolRegistry = options.poolRegistry
	self._contentRegistry = options.contentRegistry
	self._clock = options.clock or os.time
	self._sessions = {}
	self._analyticsFailures = 0
	self._initialCash = options.initialCash or PhaseThreeConfig.InitialCash
	self._initialAccessTier = options.initialAccessTier or PhaseThreeConfig.InitialAccessTier
	self._initialStorageCapacity = options.initialStorageCapacity or PhaseThreeConfig.InitialStorageCapacity
	self._onRecoveryCommitted = options.onRecoveryCommitted
	self._recoveryPartLoop = options.recoveryPartLoopService
	self._deliveryOperationIdFactory = options.deliveryOperationIdFactory or IdService.newOperationId
	self._analytics = options.analyticsDispatcher or AnalyticsDispatcher.new(nil, self._clock)
	self._boundary = TransactionBoundary.new({ clock = self._clock, onRecord = options.onTransactionRecord })
	local onRecoveryPrepared = options.onRecoveryPrepared
	if self._recoveryPartLoop ~= nil then
		onRecoveryPrepared = function(recovery: any)
			return self._recoveryPartLoop:registerCommittedRecovery(recovery)
		end
	end
	self._recoveryService = RecoveryService.new({
		poolRegistry = self._poolRegistry,
		contentRegistry = self._contentRegistry,
		seedSource = options.seedSource,
		clock = self._clock,
		getBalance = function(userId: number, _currencyDefinitionId: string)
			local session = self._sessions[userId]
			return if session then session.cash else 0
		end,
		setBalance = function(userId: number, _currencyDefinitionId: string, amount: number)
			local session = self._sessions[userId]
			if session then session.cash = amount end
		end,
		getAccessTier = function(userId: number)
			local session = self._sessions[userId]
			return if session then session.accessTier else 0
		end,
		onRecoveryPrepared = onRecoveryPrepared,
		onTransactionRecord = options.onRecoveryTransactionRecord,
	})
	return self
end

function RecoveryExperienceService:_session(userId: number): any
	return self._sessions[userId]
end

function RecoveryExperienceService:_emit(session: any, name: string, properties: any)
	local dispatched = self._analytics:dispatch({
		name = name,
		version = 1,
		userId = session.userId,
		sessionId = session.sessionId,
		properties = properties,
	})
	if not dispatched.ok then self._analyticsFailures += 1 end
end

function RecoveryExperienceService:_transitionPresentation(session: any, target: string): any
	if not RecoveryPresentationTypes.canTransition(session.presentation.stage, target) then
		return Result.err(ErrorCodes.INVALID_STATE, "error.recovery_experience.presentation_transition")
	end
	session.presentation.stage = target
	session.presentation.revision += 1
	if target == RecoveryPresentationTypes.Stages.Idle then
		session.presentation.recoveryOperationId = nil
		session.presentation.reducedMotion = false
		session.presentation.skipRequested = false
		session.presentation.startedAt = nil
	end
	return Result.ok(session.presentation)
end

function RecoveryExperienceService:_clientRecovery(intake: any): any
	if intake == nil then return nil end
	local result = intake.result
	local clientRecovery = {
		recoveryOperationId = intake.recoveryOperationId,
		vehicleId = result.vehicleRecord.uid,
		vehicleDefinitionId = result.selectedVehicleDefinitionId,
		vehicleDisplayName = "Ironclad Mule",
		trimDefinitionId = result.selectedTrimDefinitionId,
		poolId = result.poolId,
		rarityTier = result.rarity.resultTier,
		state = intake.runtimeState,
		visualFamily = {
			id = intake.visualFamily.id,
			displayName = intake.visualFamily.displayName,
			bodyStyle = intake.visualFamily.bodyStyle,
			classification = "PROTOTYPE VISUAL FAMILY",
		},
	}
	if self._recoveryPartLoop == nil then
		clientRecovery.conditionBandId = result.conditionBandId
		clientRecovery.mechanicalHealthPercent = math.floor(result.mechanicalHealth * 100 + 0.5)
		clientRecovery.mileage = result.vehicleRecord.mileage
		clientRecovery.historyDefinitionId = result.history.historyDefinitionId
		clientRecovery.estimatedMinimum = result.preliminaryValue.estimatedMinimum
		clientRecovery.estimatedMaximum = result.preliminaryValue.estimatedMaximum
		clientRecovery.quickSellOffer = result.preliminaryValue.quickSellValue
	end
	return clientRecovery
end

function RecoveryExperienceService:_newDeliveryOperationId()
	if self._recoveryPartLoop == nil then return Result.ok(nil) end
	local operationOk, operationId = pcall(self._deliveryOperationIdFactory)
	if not operationOk or not Id.isOperationId(operationId) then
		return Result.err(ErrorCodes.INTERNAL_FAILURE, "error.recovery_experience.delivery_operation")
	end
	return Result.ok(operationId)
end

function RecoveryExperienceService:_completeAuthoritativeDelivery(session: any, recoveryOperationId: string)
	if self._recoveryPartLoop == nil then return Result.ok(true) end
	local intake = session.intake
	if intake == nil
		or intake.recoveryOperationId ~= recoveryOperationId
		or not Id.isOperationId(intake.deliveryOperationId) then
		return Result.err(ErrorCodes.INVALID_STATE, "error.recovery_experience.delivery_registration")
	end
	return self._recoveryPartLoop:completeDelivery({
		operationId = intake.deliveryOperationId,
		actorUserId = session.userId,
		recoveryId = intake.result.auditId,
		vehicleId = intake.result.vehicleRecord.uid,
	})
end

function RecoveryExperienceService:_clientState(session: any): any
	local guarantee = self._recoveryService:getGuaranteeState(session.userId)
	local sources = RecoverySourceViewService.describeAll(self._poolRegistry, guarantee.value, session.accessTier)
	return DeepFreeze.copy({
		cash = session.cash,
		currencyDefinitionId = "cash",
		storage = {
			used = countArray(session.storedVehicles),
			capacity = session.storageCapacity,
		},
		upgrade = {
			upgradeId = PhaseThreeConfig.Upgrade.upgradeId,
			displayName = PhaseThreeConfig.Upgrade.displayName,
			cost = PhaseThreeConfig.Upgrade.cost,
			owned = session.upgradeOwned,
			capacityAdded = PhaseThreeConfig.Upgrade.capacityAdded,
		},
		presentation = {
			stage = session.presentation.stage,
			recoveryOperationId = session.presentation.recoveryOperationId,
			reducedMotion = session.presentation.reducedMotion,
			skipRequested = session.presentation.skipRequested,
			revision = session.presentation.revision,
		},
		intake = self:_clientRecovery(session.intake),
		sources = sources.value,
		recoveryCount = session.recoveryCount,
		firstTimeObjective = if session.recoveryCount == 0 then "Your first Municipal recovery is ready." else nil,
	})
end

function RecoveryExperienceService:beginSession(userId: number, sessionId: string)
	if not ValueValidator.isNonNegativeInteger(userId) or userId <= 0 or not Id.isSessionId(sessionId) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.recovery_experience.session")
	end
	local existing = self._sessions[userId]
	if existing then
		existing.sessionId = sessionId
		return Result.ok(self:_clientState(existing))
	end
	local session = {
		userId = userId,
		sessionId = sessionId,
		cash = self._initialCash,
		accessTier = self._initialAccessTier,
		storageCapacity = self._initialStorageCapacity,
		storedVehicles = {},
		completedRecoveryOperations = {},
		intake = nil,
		presentation = makePresentation(),
		upgradeOwned = false,
		recoveryCount = 0,
	}
	self._sessions[userId] = session
	return Result.ok(self:_clientState(session))
end

function RecoveryExperienceService:getState(userId: number)
	local session = self:_session(userId)
	if session == nil then return Result.err(ErrorCodes.NOT_FOUND, "error.recovery_experience.session_missing") end
	return Result.ok(self:_clientState(session))
end

function RecoveryExperienceService:terminalOpened(userId: number)
	local session = self:_session(userId)
	if session == nil then return Result.err(ErrorCodes.NOT_FOUND, "error.recovery_experience.session_missing") end
	self:_emit(session, "terminal_opened", { terminal_id = "yard_crane_terminal" })
	return Result.ok(self:_clientState(session))
end

function RecoveryExperienceService:viewSource(userId: number, poolId: string)
	local session = self:_session(userId)
	if session == nil then return Result.err(ErrorCodes.NOT_FOUND, "error.recovery_experience.session_missing") end
	local pool = self._poolRegistry.byId[poolId]
	if pool == nil then return Result.err(ErrorCodes.NOT_FOUND, "error.recovery_experience.pool") end
	self:_emit(session, "recovery_source_viewed", { pool_id = pool.poolId })
	local guarantee = self._recoveryService:getGuaranteeState(userId)
	return RecoverySourceViewService.describe(pool, guarantee.value, session.accessTier)
end

function RecoveryExperienceService:startRecovery(userId: number, request: any)
	if not validateExactFields(request, { operationId = true, poolId = true, reducedMotion = true })
		or not Id.isOperationId(request.operationId)
		or not Id.isDefinitionId(request.poolId)
		or type(request.reducedMotion) ~= "boolean" then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.recovery_experience.start_request")
	end
	local session = self:_session(userId)
	if session == nil then return Result.err(ErrorCodes.NOT_FOUND, "error.recovery_experience.session_missing") end
	if session.completedRecoveryOperations[request.operationId] ~= nil then
		return Result.err(ErrorCodes.CONFLICT, "error.recovery_experience.recovery_completed")
	end
	if session.intake ~= nil and session.intake.recoveryOperationId == request.operationId then
		if session.intake.result.poolId ~= request.poolId then
			return Result.err(ErrorCodes.CONFLICT, "error.recovery_experience.operation_reused")
		end
		local replay = Result.ok({ commit = self:_clientRecovery(session.intake), state = self:_clientState(session) })
		replay.replayed = true
		return replay
	end
	if session.intake ~= nil or session.presentation.stage ~= RecoveryPresentationTypes.Stages.Idle then
		return Result.err(ErrorCodes.INVALID_STATE, "error.recovery_experience.intake_occupied")
	end
	local pool = self._poolRegistry.byId[request.poolId]
	if pool == nil then return Result.err(ErrorCodes.NOT_FOUND, "error.recovery_experience.pool") end
	local isSecondRecovery = session.recoveryCount >= 1
	self:_emit(session, "recovery_started", {
		pool_id = pool.poolId,
		cost_amount = pool.baseCost,
		currency_definition_id = pool.currencyDefinitionId,
		is_second_recovery = isSecondRecovery,
	})
	if isSecondRecovery then self:_emit(session, "second_recovery_started", { pool_id = pool.poolId }) end
	local deliveryOperation = self:_newDeliveryOperationId()
	if not deliveryOperation.ok then return deliveryOperation end
	local recovered = self._recoveryService:recover({
		operationId = request.operationId,
		playerUserId = userId,
		poolId = request.poolId,
	})
	if not recovered.ok then return recovered end
	local result = recovered.value
	local transaction = self._recoveryService:getTransaction(request.operationId)
	if not transaction.ok or transaction.value.status ~= TransactionTypes.Statuses.Committed then
		return Result.err(ErrorCodes.INTERNAL_FAILURE, "error.recovery_experience.commit_missing")
	end
	session.intake = {
		recoveryOperationId = request.operationId,
		deliveryOperationId = deliveryOperation.value,
		result = result,
		runtimeState = "InTransit",
		visualFamily = visualFamilyForSeed(result.generationSeed),
	}
	session.recoveryCount += 1
	session.presentation.recoveryOperationId = request.operationId
	session.presentation.reducedMotion = request.reducedMotion
	session.presentation.skipRequested = false
	session.presentation.startedAt = self._clock()
	local transitioned = self:_transitionPresentation(session, RecoveryPresentationTypes.Stages.Committed)
	if not transitioned.ok then return transitioned end
	self:_emit(session, "recovery_committed", {
		operation_id = request.operationId,
		vehicle_id = result.vehicleRecord.uid,
		pool_id = result.poolId,
		rarity_tier = rarityDefinitionId(result.rarity.resultTier),
	})
	if self._onRecoveryCommitted then pcall(self._onRecoveryCommitted, request.operationId, result) end
	return Result.ok({ commit = self:_clientRecovery(session.intake), state = self:_clientState(session) })
end

function RecoveryExperienceService:beginReveal(userId: number, recoveryOperationId: string)
	local session = self:_session(userId)
	if session == nil or session.intake == nil or session.intake.recoveryOperationId ~= recoveryOperationId then
		return Result.err(ErrorCodes.NOT_FOUND, "error.recovery_experience.recovery_missing")
	end
	local transaction = self._recoveryService:getTransaction(recoveryOperationId)
	if not transaction.ok or transaction.value.status ~= TransactionTypes.Statuses.Committed then
		return Result.err(ErrorCodes.INVALID_STATE, "error.recovery_experience.not_committed")
	end
	local transitioned = self:_transitionPresentation(session, RecoveryPresentationTypes.Stages.Revealing)
	if not transitioned.ok then return transitioned end
	self:_emit(session, "reveal_started", {
		operation_id = recoveryOperationId,
		reduced_motion = session.presentation.reducedMotion,
	})
	return Result.ok({ commit = self:_clientRecovery(session.intake), state = self:_clientState(session) })
end

function RecoveryExperienceService:requestSkip(userId: number, recoveryOperationId: string)
	local session = self:_session(userId)
	if session == nil or session.intake == nil or session.intake.recoveryOperationId ~= recoveryOperationId then
		return Result.err(ErrorCodes.NOT_FOUND, "error.recovery_experience.recovery_missing")
	end
	if session.presentation.stage ~= RecoveryPresentationTypes.Stages.Revealing then
		return Result.err(ErrorCodes.INVALID_STATE, "error.recovery_experience.skip_stage")
	end
	if not session.presentation.skipRequested then
		session.presentation.skipRequested = true
		session.presentation.revision += 1
		self:_emit(session, "reveal_skipped", { operation_id = recoveryOperationId })
	end
	return Result.ok(self:_clientState(session))
end

function RecoveryExperienceService:isSkipRequested(userId: number, recoveryOperationId: string): boolean
	local session = self:_session(userId)
	return session ~= nil
		and session.intake ~= nil
		and session.intake.recoveryOperationId == recoveryOperationId
		and session.presentation.skipRequested == true
end

function RecoveryExperienceService:beginDelivery(userId: number, recoveryOperationId: string)
	local session = self:_session(userId)
	if session == nil or session.intake == nil or session.intake.recoveryOperationId ~= recoveryOperationId then
		return Result.err(ErrorCodes.NOT_FOUND, "error.recovery_experience.recovery_missing")
	end
	local transitioned = self:_transitionPresentation(session, RecoveryPresentationTypes.Stages.Delivering)
	if not transitioned.ok then return transitioned end
	self:_emit(session, "reveal_completed", { operation_id = recoveryOperationId })
	self:_emit(session, "crane_delivery_started", {
		operation_id = recoveryOperationId,
		vehicle_id = session.intake.result.vehicleRecord.uid,
	})
	return Result.ok({ commit = self:_clientRecovery(session.intake), state = self:_clientState(session) })
end

function RecoveryExperienceService:completeDelivery(userId: number, recoveryOperationId: string)
	local session = self:_session(userId)
	if session == nil or session.intake == nil or session.intake.recoveryOperationId ~= recoveryOperationId then
		return Result.err(ErrorCodes.NOT_FOUND, "error.recovery_experience.recovery_missing")
	end
	if session.presentation.stage ~= RecoveryPresentationTypes.Stages.Delivering then
		return Result.err(ErrorCodes.INVALID_STATE, "error.recovery_experience.delivery_stage")
	end
	local authoritativeDelivery = self:_completeAuthoritativeDelivery(session, recoveryOperationId)
	if not authoritativeDelivery.ok then return authoritativeDelivery end
	session.intake.runtimeState = "Stored"
	local transitioned = self:_transitionPresentation(session, RecoveryPresentationTypes.Stages.AwaitingDisposition)
	if not transitioned.ok then return transitioned end
	self:_emit(session, "crane_delivery_completed", {
		operation_id = recoveryOperationId,
		vehicle_id = session.intake.result.vehicleRecord.uid,
	})
	return Result.ok({ commit = self:_clientRecovery(session.intake), state = self:_clientState(session) })
end

function RecoveryExperienceService:recoverPresentation(userId: number, recoveryOperationId: string)
	local session = self:_session(userId)
	if session == nil or session.intake == nil or session.intake.recoveryOperationId ~= recoveryOperationId then
		return Result.err(ErrorCodes.NOT_FOUND, "error.recovery_experience.recovery_missing")
	end
	local authoritativeDelivery = self:_completeAuthoritativeDelivery(session, recoveryOperationId)
	if not authoritativeDelivery.ok then return authoritativeDelivery end
	if session.presentation.stage == RecoveryPresentationTypes.Stages.AwaitingDisposition then
		return Result.ok({ commit = self:_clientRecovery(session.intake), state = self:_clientState(session) })
	end
	if session.presentation.stage == RecoveryPresentationTypes.Stages.Idle then
		return Result.err(ErrorCodes.INVALID_STATE, "error.recovery_experience.recovery_idle")
	end
	session.intake.runtimeState = "Stored"
	local transitioned = self:_transitionPresentation(session, RecoveryPresentationTypes.Stages.AwaitingDisposition)
	if not transitioned.ok then return transitioned end
	return Result.ok({ commit = self:_clientRecovery(session.intake), state = self:_clientState(session), presentationRecovered = true })
end

function RecoveryExperienceService:_disposition(userId: number, request: any, disposition: string)
	if not validateExactFields(request, { operationId = true, recoveryOperationId = true })
		or not Id.isOperationId(request.operationId)
		or not Id.isOperationId(request.recoveryOperationId) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.recovery_experience.disposition_request")
	end
	local session = self:_session(userId)
	if session == nil then return Result.err(ErrorCodes.NOT_FOUND, "error.recovery_experience.session_missing") end
	local transactionRequest = {
		operationId = request.operationId,
		transactionDefinitionId = if disposition == "store" then "store_recovered_vehicle" else "quick_sell_recovered_vehicle",
		intentDefinitionId = if disposition == "store" then "request_store_vehicle" else "request_quick_sell_vehicle",
		actorUserId = userId,
		createdAt = self._clock(),
		payload = { recoveryOperationId = request.recoveryOperationId },
	}
	local outcome = self._boundary:execute(transactionRequest, {
		authorize = function()
			return session.intake ~= nil
				and session.intake.recoveryOperationId == request.recoveryOperationId
				and session.presentation.stage == RecoveryPresentationTypes.Stages.AwaitingDisposition
		end,
		validatePreconditions = function()
			return disposition ~= "store" or #session.storedVehicles < session.storageCapacity
		end,
	}, function()
		local intake = session.intake
		if intake == nil then return Result.err(ErrorCodes.INVALID_STATE, "error.recovery_experience.intake_missing") end
		local vehicleId = intake.result.vehicleRecord.uid
		local outcomeValue
		if disposition == "store" then
			intake.runtimeState = "Stored"
			table.insert(session.storedVehicles, intake)
			outcomeValue = {
				disposition = "Stored",
				vehicleId = vehicleId,
				recoveryOperationId = request.recoveryOperationId,
				slotIndex = #session.storedVehicles,
				amount = 0,
			}
			self:_emit(session, "vehicle_stored", {
				vehicle_id = vehicleId,
				recovery_operation_id = request.recoveryOperationId,
				storage_used = #session.storedVehicles,
				storage_capacity = session.storageCapacity,
			})
		else
			local amount = intake.result.preliminaryValue.quickSellValue
			session.cash += amount
			intake.runtimeState = "Sold"
			outcomeValue = {
				disposition = "Sold",
				vehicleId = vehicleId,
				recoveryOperationId = request.recoveryOperationId,
				amount = amount,
			}
			self:_emit(session, "vehicle_quick_sold", {
				vehicle_id = vehicleId,
				recovery_operation_id = request.recoveryOperationId,
				amount = amount,
				currency_definition_id = "cash",
			})
		end
		session.completedRecoveryOperations[request.recoveryOperationId] = disposition
		session.intake = nil
		local transitioned = self:_transitionPresentation(session, RecoveryPresentationTypes.Stages.Idle)
		if not transitioned.ok then return transitioned end
		outcomeValue.state = self:_clientState(session)
		return Result.ok(outcomeValue)
	end)
	return outcome
end

function RecoveryExperienceService:storeVehicle(userId: number, request: any)
	return self:_disposition(userId, request, "store")
end

function RecoveryExperienceService:quickSellVehicle(userId: number, request: any)
	if self._recoveryPartLoop ~= nil then
		return Result.err(ErrorCodes.INVALID_STATE, "error.recovery_experience.quick_sell_deferred")
	end
	return self:_disposition(userId, request, "quick_sell")
end

function RecoveryExperienceService:purchaseUpgrade(userId: number, request: any)
	if not validateExactFields(request, { operationId = true, upgradeId = true })
		or not Id.isOperationId(request.operationId)
		or not Id.isDefinitionId(request.upgradeId) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.recovery_experience.upgrade_request")
	end
	local session = self:_session(userId)
	if session == nil then return Result.err(ErrorCodes.NOT_FOUND, "error.recovery_experience.session_missing") end
	if request.upgradeId ~= PhaseThreeConfig.Upgrade.upgradeId then
		return Result.err(ErrorCodes.NOT_FOUND, "error.recovery_experience.upgrade_missing")
	end
	return self._boundary:execute({
		operationId = request.operationId,
		transactionDefinitionId = "purchase_property_upgrade",
		intentDefinitionId = "request_property_upgrade",
		actorUserId = userId,
		createdAt = self._clock(),
		payload = { upgradeId = request.upgradeId },
	}, {
		authorize = function() return session.cash >= PhaseThreeConfig.Upgrade.cost end,
		validatePreconditions = function()
			return not session.upgradeOwned and session.storageCapacity < PhaseThreeConfig.MaximumStorageCapacity
		end,
	}, function()
		session.cash -= PhaseThreeConfig.Upgrade.cost
		session.upgradeOwned = true
		session.storageCapacity = math.min(
			PhaseThreeConfig.MaximumStorageCapacity,
			session.storageCapacity + PhaseThreeConfig.Upgrade.capacityAdded
		)
		self:_emit(session, "property_upgrade_purchased", {
			operation_id = request.operationId,
			upgrade_id = request.upgradeId,
			cost_amount = PhaseThreeConfig.Upgrade.cost,
			currency_definition_id = "cash",
		})
		return Result.ok({
			upgradeId = request.upgradeId,
			owned = true,
			state = self:_clientState(session),
		})
	end)
end

function RecoveryExperienceService:getRecoveryTransaction(operationId: string)
	return self._recoveryService:getTransaction(operationId)
end

function RecoveryExperienceService:getExperienceTransaction(operationId: string)
	return self._boundary:getRecord(operationId)
end

function RecoveryExperienceService:getCommittedRecovery(operationId: string)
	return self._recoveryService:getRecovery(operationId)
end

function RecoveryExperienceService:getAnalyticsFailureCount(): number
	return self._analyticsFailures
end

return RecoveryExperienceService
