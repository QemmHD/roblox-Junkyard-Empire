--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local DeepFreeze = require(Shared.Util.DeepFreeze)
local ErrorCodes = require(Shared.Util.ErrorCodes)
local Id = require(Shared.Util.Id)
local Result = require(Shared.Util.Result)
local ValueValidator = require(Shared.Validation.ValueValidator)
local RecoveryGenerationService = require(script.Parent.RecoveryGenerationService)
local SalvageGuaranteeService = require(script.Parent.SalvageGuaranteeService)
local TransactionBoundary = require(script.Parent.TransactionBoundary)

local RecoveryService = {}
RecoveryService.__index = RecoveryService

function RecoveryService.new(options: any)
	assert(type(options) == "table", "options required")
	assert(type(options.poolRegistry) == "table" and type(options.contentRegistry) == "table", "registries required")
	assert(type(options.seedSource) == "function", "server seed source required")
	assert(type(options.getBalance) == "function" and type(options.setBalance) == "function", "memory balance adapter required")
	assert(type(options.getAccessTier) == "function", "access resolver required")
	assert(options.onRecoveryPrepared == nil or type(options.onRecoveryPrepared) == "function", "onRecoveryPrepared must be a function")
	local self = setmetatable({}, RecoveryService)
	self._poolRegistry = options.poolRegistry
	self._contentRegistry = options.contentRegistry
	self._seedSource = options.seedSource
	self._getBalance = options.getBalance
	self._setBalance = options.setBalance
	self._getAccessTier = options.getAccessTier
	self._clock = options.clock or os.time
	self._onRecoveryPrepared = options.onRecoveryPrepared
	self._guaranteeStates = {}
	self._vehicleIds = {}
	self._results = {}
	self._boundary = TransactionBoundary.new({ clock = self._clock, onRecord = options.onTransactionRecord })
	return self
end

function RecoveryService:recover(request: any)
	local allowedRequestFields = { operationId = true, playerUserId = true, poolId = true }
	if type(request) == "table" then
		for key in request do
			if type(key) ~= "string" or not allowedRequestFields[key] then
				return Result.err(ErrorCodes.VALIDATION_FAILED, "error.recovery_service.unexpected_field")
			end
		end
	end
	if type(request) ~= "table" or not Id.isOperationId(request.operationId)
		or not ValueValidator.isNonNegativeInteger(request.playerUserId) or request.playerUserId <= 0
		or not Id.isDefinitionId(request.poolId) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.recovery_service.request")
	end
	local pool = self._poolRegistry.byId[request.poolId]
	if pool == nil then return Result.err(ErrorCodes.NOT_FOUND, "error.recovery_service.pool") end
	local requestedAt = self._clock()
	local transactionRequest = {
		operationId = request.operationId,
		transactionDefinitionId = "recovery_purchase",
		intentDefinitionId = "server_recovery_commit",
		actorUserId = request.playerUserId,
		createdAt = requestedAt,
		payload = { poolId = pool.poolId, poolVersion = pool.version },
	}
	local outcome = self._boundary:execute(transactionRequest, {
		authorize = function()
			return self._getAccessTier(request.playerUserId) >= pool.accessTier
				and self._getBalance(request.playerUserId, pool.currencyDefinitionId) >= pool.baseCost
		end,
	}, function()
		local seed = self._seedSource()
		if not ValueValidator.isNonNegativeInteger(seed) then
			return Result.err(ErrorCodes.INTERNAL_FAILURE, "error.recovery_service.seed")
		end
		local guaranteeState = self._guaranteeStates[request.playerUserId] or SalvageGuaranteeService.createState()
		local generated = RecoveryGenerationService.generate(pool, {
			operationId = request.operationId,
			playerUserId = request.playerUserId,
			seed = seed,
			timestamp = math.max(requestedAt, self._clock()),
			guaranteeState = guaranteeState,
		}, self._contentRegistry)
		if not generated.ok then return generated end
		if self._vehicleIds[generated.value.vehicleRecord.uid] then
			return Result.err(ErrorCodes.CONFLICT, "error.recovery_service.duplicate_vehicle")
		end
		local balanceBefore = self._getBalance(request.playerUserId, pool.currencyDefinitionId)
		if balanceBefore < pool.baseCost then
			return Result.err(ErrorCodes.INVALID_STATE, "error.recovery_service.balance_changed")
		end
		if self._onRecoveryPrepared ~= nil then
			local hookOk, prepared = pcall(self._onRecoveryPrepared, generated.value)
			if not hookOk or type(prepared) ~= "table" or type(prepared.ok) ~= "boolean" then
				return Result.err(ErrorCodes.INTERNAL_FAILURE, "error.recovery_service.prepared_hook")
			end
			if not prepared.ok then return prepared end
		end
		self._setBalance(request.playerUserId, pool.currencyDefinitionId, balanceBefore - pool.baseCost)
		self._guaranteeStates[request.playerUserId] = generated.value.guarantee.stateAfter
		self._vehicleIds[generated.value.vehicleRecord.uid] = request.operationId
		self._results[request.operationId] = generated.value
		return Result.ok(generated.value)
	end)
	if not outcome.ok then return outcome end
	local protected = Result.ok(DeepFreeze.copy(outcome.value))
	if outcome.replayed then protected.replayed = true end
	return protected
end

function RecoveryService:getRecovery(operationId: string)
	if not Id.isOperationId(operationId) then return Result.err(ErrorCodes.VALIDATION_FAILED, "error.recovery_service.operation") end
	local recovery = self._results[operationId]
	if recovery == nil then return Result.err(ErrorCodes.NOT_FOUND, "error.recovery_service.result") end
	return Result.ok(DeepFreeze.copy(recovery))
end

function RecoveryService:getGuaranteeState(playerUserId: number)
	local state = self._guaranteeStates[playerUserId] or SalvageGuaranteeService.createState()
	return Result.ok(DeepFreeze.copy(state))
end

function RecoveryService:getTransaction(operationId: string)
	return self._boundary:getRecord(operationId)
end

return RecoveryService
