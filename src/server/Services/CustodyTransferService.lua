--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local DeepFreeze = require(Shared.Util.DeepFreeze)
local ErrorCodes = require(Shared.Util.ErrorCodes)
local Id = require(Shared.Util.Id)
local Result = require(Shared.Util.Result)
local CustodyRecoveryOutcomeValidator = require(Shared.Validation.CustodyRecoveryOutcomeValidator)
local ValueValidator = require(Shared.Validation.ValueValidator)
local TransactionBoundary = require(script.Parent.TransactionBoundary)

local CustodyTransferService = {}
CustodyTransferService.__index = CustodyTransferService

local REQUEST_KEYS = {
	operationId = true,
	actorUserId = true,
	vehicleId = true,
	expectedOwnerUserId = true,
	newOwnerUserId = true,
}

local function positiveUserId(value: any): boolean
	return ValueValidator.isNonNegativeInteger(value) and value > 0
end

local function validateRequest(request: any)
	if type(request) ~= "table" then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.custody.request")
	end
	for key in request do
		if type(key) ~= "string" or not REQUEST_KEYS[key] then
			return Result.err(ErrorCodes.VALIDATION_FAILED, "error.custody.unexpected_field")
		end
	end
	if not Id.isOperationId(request.operationId)
		or not Id.isUniqueId(request.vehicleId, "veh")
		or not positiveUserId(request.actorUserId)
		or not positiveUserId(request.expectedOwnerUserId)
		or not positiveUserId(request.newOwnerUserId)
		or request.newOwnerUserId == request.expectedOwnerUserId then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.custody.request")
	end
	return Result.ok(request)
end

local function transactionRequest(request: any, partRecords: {any}, createdAt: number)
	local partIds = {}
	for _, partRecord in partRecords do partIds[partRecord.uid] = true end
	return {
		operationId = request.operationId,
		transactionDefinitionId = "vehicle_custody_transfer",
		intentDefinitionId = "server_transfer_vehicle_bundle",
		actorUserId = request.actorUserId,
		createdAt = createdAt,
		payload = {
			vehicleId = request.vehicleId,
			expectedOwnerUserId = request.expectedOwnerUserId,
			newOwnerUserId = request.newOwnerUserId,
			partIds = partIds,
		},
	}
end

function CustodyTransferService.new(options: any)
	assert(type(options) == "table" and type(options.provenanceLedger) == "table", "provenanceLedger required")
	assert(type(options.provenanceLedger.appendOwnershipBundle) == "function", "valid provenanceLedger required")
	local self = setmetatable({}, CustodyTransferService)
	self._ledger = options.provenanceLedger
	self._recoveryService = options.custodyRecoveryService
	assert(self._recoveryService == nil
		or (type(self._recoveryService.preview) == "function"
			and type(self._recoveryService.recover) == "function"
			and type(self._recoveryService.usesProvenanceLedger) == "function"
			and self._recoveryService:usesProvenanceLedger(self._ledger)), "recovery service and provenanceLedger must match")
	self._clock = options.clock or os.time
	self._boundary = TransactionBoundary.new({
		clock = self._clock,
		onRecord = options.onTransactionRecord,
	})
	return self
end

function CustodyTransferService:usesProvenanceLedger(provenanceLedger: any): boolean
	return self._ledger == provenanceLedger
end

function CustodyTransferService:hasCustodyRecoveryService(): boolean
	return self._recoveryService ~= nil
end

function CustodyTransferService:transferVehicleBundle(request: any, vehicleRecord: any, partRecords: any)
	local requestValidation = validateRequest(request)
	if not requestValidation.ok then return requestValidation end
	if type(vehicleRecord) ~= "table" or vehicleRecord.uid ~= request.vehicleId
		or not ValueValidator.isArray(partRecords) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.custody.bundle")
	end
	local partIds = {}
	for _, partRecord in partRecords do
		if type(partRecord) ~= "table" or not Id.isUniqueId(partRecord.uid, "part") or partIds[partRecord.uid] then
			return Result.err(ErrorCodes.VALIDATION_FAILED, "error.custody.part_identity")
		end
		partIds[partRecord.uid] = true
	end
	local clockOk, requestedAt = pcall(self._clock)
	if not clockOk or not ValueValidator.isNonNegativeInteger(requestedAt) then
		return Result.err(ErrorCodes.INTERNAL_FAILURE, "error.custody.clock")
	end
	local boundaryRequest = transactionRequest(request, partRecords, requestedAt)
	local outcome = self._boundary:execute(boundaryRequest, {
		authorize = function()
			return request.actorUserId == request.expectedOwnerUserId
				and vehicleRecord.ownerUserId == request.actorUserId
		end,
	}, function()
		local transferred = self._ledger:appendOwnershipBundle(vehicleRecord, partRecords, {
			operationId = request.operationId,
			actorUserId = request.actorUserId,
			expectedOwnerUserId = request.expectedOwnerUserId,
			newOwnerUserId = request.newOwnerUserId,
		})
		if not transferred.ok then return transferred end
		return transferred
	end)
	if not outcome.ok then return outcome end
	local protected = Result.ok(DeepFreeze.copy(outcome.value))
	if outcome.replayed then protected.replayed = true end
	return protected
end

function CustodyTransferService:hydrateTransaction(record: any, outcome: any?)
	local hydrated = self._boundary:hydrate(record, outcome)
	if not hydrated.ok then return hydrated end
	local protected = Result.ok(DeepFreeze.copy(hydrated.value))
	if hydrated.replayed then protected.replayed = true end
	if hydrated.hydrated then protected.hydrated = true end
	return protected
end

function CustodyTransferService:validateTransactionHydration(record: any, outcome: any?)
	local validated = self._boundary:validateHydration(record, outcome)
	if not validated.ok then return validated end
	local protected = Result.ok(DeepFreeze.copy(validated.value))
	if validated.value.replayed then protected.replayed = true end
	return protected
end

function CustodyTransferService:reconcileRecoveredTransfer(operationId: string)
	if not Id.isOperationId(operationId) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.custody.recovery_operation")
	end
	if self._recoveryService == nil then
		return Result.err(ErrorCodes.PERSISTENCE_UNAVAILABLE, "error.custody.recovery_service")
	end
	local previewed = self._recoveryService:preview(operationId)
	if not previewed.ok then return previewed end
	local writeSet = previewed.value.writeSet
	local request = {
		operationId = writeSet.operationId,
		actorUserId = writeSet.actorUserId,
		vehicleId = writeSet.vehicleId,
		expectedOwnerUserId = writeSet.ownerUserIdBefore,
		newOwnerUserId = writeSet.ownerUserIdAfter,
	}
	local requestValidation = validateRequest(request)
	if not requestValidation.ok then return requestValidation end
	local boundaryRequest = transactionRequest(request, writeSet.partRecords, writeSet.preparedAt)
	local reconciliationRequest = self._boundary:validateReconciliationRequest(boundaryRequest)
	if not reconciliationRequest.ok then return reconciliationRequest end
	local recovered = self._recoveryService:recover(operationId)
	if not recovered.ok then return recovered end
	local recoveryValidation = CustodyRecoveryOutcomeValidator.validate(recovered.value)
	if not recoveryValidation.ok then return recoveryValidation end
	writeSet = recovered.value.writeSet
	local committedOutcome = Result.ok(writeSet)
	local reconciled = self._boundary:reconcileCommitted(boundaryRequest, committedOutcome, {
		validateEvidence = function(_, candidateOutcome)
			return candidateOutcome.value == writeSet
				and CustodyRecoveryOutcomeValidator.validate(recovered.value).ok
		end,
	})
	if not reconciled.ok then return reconciled end
	local protected = Result.ok(DeepFreeze.copy(reconciled.value))
	if reconciled.replayed then protected.replayed = true end
	if reconciled.reconciled then protected.reconciled = true end
	return protected
end

function CustodyTransferService:getTransaction(operationId: string)
	return self._boundary:getRecord(operationId)
end

return CustodyTransferService
