--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local PartRemovalConfig = require(Shared.Config.PartRemovalConfig)
local PartRecordTypes = require(Shared.Types.PartRecordTypes)
local PartRemovalTypes = require(Shared.Types.PartRemovalTypes)
local DeepFreeze = require(Shared.Util.DeepFreeze)
local ErrorCodes = require(Shared.Util.ErrorCodes)
local Id = require(Shared.Util.Id)
local Result = require(Shared.Util.Result)
local ValueValidator = require(Shared.Validation.ValueValidator)
local PartRecordValidator = require(Shared.Validation.PartRecordValidator)
local PartRemovalReceiptValidator = require(Shared.Validation.PartRemovalReceiptValidator)
local PartRemovalWriteSetValidator = require(Shared.Validation.PartRemovalWriteSetValidator)
local VehicleRecordValidator = require(Shared.Validation.VehicleRecordValidator)
local TransactionBoundary = require(script.Parent.TransactionBoundary)

local PartRemovalService = {}
PartRemovalService.__index = PartRemovalService

local REQUEST_KEYS = {
	operationId = true,
	actorUserId = true,
	vehicleId = true,
	partId = true,
	slotDefinitionId = true,
}

local function copy(value: any): any
	if type(value) ~= "table" then return value end
	local result = {}
	for key, child in value do result[copy(key)] = copy(child) end
	return result
end

local function positiveUserId(value: any): boolean
	return ValueValidator.isNonNegativeInteger(value) and value > 0
end

local function validateRequest(request: any)
	if type(request) ~= "table" then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.part_removal.request")
	end
	local count = 0
	for key in request do
		if type(key) ~= "string" or not REQUEST_KEYS[key] then
			return Result.err(ErrorCodes.VALIDATION_FAILED, "error.part_removal.unexpected_field")
		end
		count += 1
	end
	if count ~= 5
		or not Id.isOperationId(request.operationId)
		or not positiveUserId(request.actorUserId)
		or not Id.isUniqueId(request.vehicleId, "veh")
		or not Id.isUniqueId(request.partId, "part")
		or not Id.isDefinitionId(request.slotDefinitionId) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.part_removal.request")
	end
	return Result.ok(request)
end

local function success(value: any, replayed: boolean?)
	local outcome = Result.ok(DeepFreeze.copy(value))
	if replayed then outcome.replayed = true end
	return outcome
end

local function receiptFor(writeSet: any): any
	local remainingInstalledPartCount = 0
	for _ in writeSet.vehicleRecord.installedPartIds do remainingInstalledPartCount += 1 end
	return {
		schemaVersion = PartRemovalTypes.RECEIPT_SCHEMA_VERSION,
		operationId = writeSet.operationId,
		vehicleId = writeSet.vehicleId,
		itemInstanceId = writeSet.partId,
		partDefinitionId = writeSet.partRecord.definitionId,
		slotDefinitionId = writeSet.slotDefinitionId,
		destinationDefinitionId = writeSet.destinationDefinitionId,
		locationState = writeSet.partRecord.location.state,
		remainingInstalledPartCount = remainingInstalledPartCount,
		completedAt = writeSet.preparedAt,
	}
end

function PartRemovalService.new(options: any)
	assert(type(options) == "table", "options required")
	assert(type(options.provenanceLedger) == "table"
		and type(options.provenanceLedger.appendPartRemoval) == "function", "provenanceLedger required")
	assert(type(options.contentRegistry) == "table" and type(options.contentRegistry.parts) == "table", "contentRegistry required")
	local self = setmetatable({}, PartRemovalService)
	self._ledger = options.provenanceLedger
	self._contentRegistry = options.contentRegistry
	self._clock = options.clock or os.time
	self._boundary = TransactionBoundary.new({
		clock = self._clock,
		onRecord = options.onTransactionRecord,
	})
	self._activeLocks = {}
	self._committedWriteSets = {}
	return self
end

function PartRemovalService:_acquire(vehicleId: string, partId: string): boolean
	local vehicleKey = "vehicle:" .. vehicleId
	local partKey = "part:" .. partId
	if self._activeLocks[vehicleKey] or self._activeLocks[partKey] then return false end
	self._activeLocks[vehicleKey] = true
	self._activeLocks[partKey] = true
	return true
end

function PartRemovalService:_release(vehicleId: string, partId: string)
	self._activeLocks["vehicle:" .. vehicleId] = nil
	self._activeLocks["part:" .. partId] = nil
end

function PartRemovalService:_validateState(request: any, vehicleRecord: any, partRecord: any)
	if vehicleRecord.ownerUserId ~= request.actorUserId
		or partRecord.location.ownerUserId ~= request.actorUserId then
		return Result.err(ErrorCodes.UNAUTHORIZED, "error.part_removal.owner")
	end
	if not PartRemovalConfig.AllowedVehicleStates[vehicleRecord.state] then
		return Result.err(ErrorCodes.INVALID_STATE, "error.part_removal.vehicle_state")
	end
	if vehicleRecord.lockedByOperationId ~= nil
		and vehicleRecord.lockedByOperationId ~= request.operationId then
		return Result.err(ErrorCodes.CONFLICT, "error.part_removal.vehicle_lock")
	end
	if partRecord.lockedByOperationId ~= nil
		and partRecord.lockedByOperationId ~= request.operationId then
		return Result.err(ErrorCodes.CONFLICT, "error.part_removal.part_lock")
	end
	if vehicleRecord.installedPartIds[request.slotDefinitionId] ~= request.partId
		or partRecord.location.state ~= PartRecordTypes.LocationStates.Installed
		or partRecord.location.vehicleId ~= request.vehicleId
		or partRecord.location.slotDefinitionId ~= request.slotDefinitionId then
		return Result.err(ErrorCodes.CONFLICT, "error.part_removal.installation")
	end
	if partRecord.discovery.discoveredAt == nil
		or partRecord.discovery.originalDiscovererUserId == nil then
		return Result.err(ErrorCodes.INVALID_STATE, "error.part_removal.undiscovered")
	end
	if #vehicleRecord.removedPartHistory >= PartRemovalConfig.MaximumRemovedPartHistory then
		return Result.err(ErrorCodes.INVALID_STATE, "error.part_removal.history_capacity")
	end
	return Result.ok(true)
end

function PartRemovalService:removePart(request: any, vehicleRecord: any, partRecord: any)
	local requestValidation = validateRequest(request)
	if not requestValidation.ok then return requestValidation end
	local vehicleValidation = VehicleRecordValidator.validate(vehicleRecord)
	if not vehicleValidation.ok then return vehicleValidation end
	if type(partRecord) ~= "table" then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.part_removal.part_record")
	end
	local partDefinition = self._contentRegistry.parts[partRecord.definitionId]
	if partDefinition == nil then return Result.err(ErrorCodes.NOT_FOUND, "error.part_removal.part_definition") end
	local partValidation = PartRecordValidator.validateAgainstDefinition(partRecord, partDefinition)
	if not partValidation.ok then return partValidation end
	if vehicleRecord.uid ~= request.vehicleId or partRecord.uid ~= request.partId then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.part_removal.record_identity")
	end

	local clockOk, requestedAt = pcall(self._clock)
	if not clockOk or not ValueValidator.isNonNegativeInteger(requestedAt) then
		return Result.err(ErrorCodes.INTERNAL_FAILURE, "error.part_removal.clock")
	end
	if not self:_acquire(request.vehicleId, request.partId) then
		return Result.err(ErrorCodes.CONFLICT, "error.part_removal.operation_locked")
	end

	local callOk, outcome = pcall(function()
		local transactionRequest = {
			operationId = request.operationId,
			transactionDefinitionId = "part_removal",
			intentDefinitionId = "server_remove_installed_part",
			actorUserId = request.actorUserId,
			createdAt = requestedAt,
			payload = {
				vehicleId = request.vehicleId,
				partId = request.partId,
				slotDefinitionId = request.slotDefinitionId,
				destinationDefinitionId = PartRemovalConfig.DestinationDefinitionId,
			},
		}
		return self._boundary:execute(transactionRequest, {
			authorize = function()
				return request.actorUserId == vehicleRecord.ownerUserId
					and request.actorUserId == partRecord.location.ownerUserId
			end,
		}, function()
			local stateValidation = self:_validateState(request, vehicleRecord, partRecord)
			if not stateValidation.ok then return stateValidation end
			local lockedVehicle = copy(vehicleRecord)
			local lockedPart = copy(partRecord)
			lockedVehicle.lockedByOperationId = request.operationId
			lockedPart.lockedByOperationId = request.operationId
			local removed = self._ledger:appendPartRemoval(lockedVehicle, lockedPart, {
				operationId = request.operationId,
				actorUserId = request.actorUserId,
				expectedOwnerUserId = request.actorUserId,
				vehicleId = request.vehicleId,
				partId = request.partId,
				slotDefinitionId = request.slotDefinitionId,
				destinationDefinitionId = PartRemovalConfig.DestinationDefinitionId,
			})
			if not removed.ok then return removed end
			local writeSetValidation = PartRemovalWriteSetValidator.validate(removed.value)
			if not writeSetValidation.ok then return writeSetValidation end
			local receipt = receiptFor(removed.value)
			local receiptValidation = PartRemovalReceiptValidator.validate(receipt)
			if not receiptValidation.ok then return receiptValidation end
			self._committedWriteSets[request.operationId] = DeepFreeze.copy(removed.value)
			return Result.ok(receipt)
		end)
	end)
	self:_release(request.vehicleId, request.partId)
	if not callOk or type(outcome) ~= "table" or type(outcome.ok) ~= "boolean" then
		return Result.err(ErrorCodes.INTERNAL_FAILURE, "error.part_removal.exception")
	end
	if not outcome.ok then return outcome end
	return success(outcome.value, outcome.replayed)
end

function PartRemovalService:getCommittedWriteSet(operationId: string)
	if not Id.isOperationId(operationId) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.part_removal.operation")
	end
	local writeSet = self._committedWriteSets[operationId]
	if writeSet == nil then return Result.err(ErrorCodes.NOT_FOUND, "error.part_removal.write_set") end
	return success(writeSet)
end

function PartRemovalService:getTransaction(operationId: string)
	return self._boundary:getRecord(operationId)
end

return PartRemovalService
