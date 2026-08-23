--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local RecoveryPartLoopConfig = require(Shared.Config.RecoveryPartLoopConfig)
local RecoveryPartLoopTypes = require(Shared.Types.RecoveryPartLoopTypes)
local DeepFreeze = require(Shared.Util.DeepFreeze)
local ErrorCodes = require(Shared.Util.ErrorCodes)
local Id = require(Shared.Util.Id)
local Result = require(Shared.Util.Result)
local ValueValidator = require(Shared.Validation.ValueValidator)
local DeliveryReceiptValidator = require(Shared.Validation.DeliveryReceiptValidator)
local PartRecordValidator = require(Shared.Validation.PartRecordValidator)
local RecoveryResultValidator = require(Shared.Validation.RecoveryResultValidator)
local VehicleRecordValidator = require(Shared.Validation.VehicleRecordValidator)
local VehicleTypes = require(Shared.Types.VehicleTypes)
local ProvenanceTypes = require(Shared.Types.ProvenanceTypes)
local IdService = require(script.Parent.IdService)

local RecoveryPartLoopService = {}
RecoveryPartLoopService.__index = RecoveryPartLoopService

local DELIVERY_REQUEST_KEYS = {
	operationId = true,
	actorUserId = true,
	recoveryId = true,
	vehicleId = true,
}

local REMOVAL_REQUEST_KEYS = {
	operationId = true,
	actorUserId = true,
	vehicleId = true,
	partId = true,
	slotDefinitionId = true,
}

local ACTION_CONTEXT_KEYS = {
	playerUserId = true,
	vehicleId = true,
	recoveryAuditId = true,
	actionDefinitionId = true,
	currentRevision = true,
	nextRevision = true,
}

local function copy(value: any): any
	if type(value) ~= "table" then return value end
	local result = {}
	for key, child in value do result[copy(key)] = copy(child) end
	return result
end

local function canonical(value: any): string
	local valueType = type(value)
	if valueType == "nil" then return "n" end
	if valueType == "boolean" then return if value then "b1" else "b0" end
	if valueType == "number" then return "d" .. string.format("%.17g", value) end
	if valueType == "string" then return "s" .. tostring(#value) .. ":" .. value end
	if valueType ~= "table" then return "unsupported" end
	local keys = {}
	for key in value do table.insert(keys, key) end
	table.sort(keys, function(first, second) return tostring(first) < tostring(second) end)
	local fragments = { "t{" }
	for _, key in keys do
		table.insert(fragments, canonical(key))
		table.insert(fragments, canonical(value[key]))
	end
	table.insert(fragments, "}")
	return table.concat(fragments)
end

local function exactFields(value: any, allowed: {[string]: boolean}, expectedCount: number): boolean
	if type(value) ~= "table" then return false end
	local count = 0
	for key in value do
		if type(key) ~= "string" or not allowed[key] then return false end
		count += 1
	end
	return count == expectedCount
end

local function positiveUserId(value: any): boolean
	return ValueValidator.isNonNegativeInteger(value) and value > 0
end

local function success(value: any, replayed: boolean?)
	local outcome = Result.ok(DeepFreeze.copy(value))
	if replayed then outcome.replayed = true end
	return outcome
end

local function lockKeysForRecovery(recovery: any): {string}
	local keys = { "operation:" .. recovery.auditId, "vehicle:" .. recovery.vehicleRecord.uid }
	for _, partId in recovery.partRecordIds do table.insert(keys, "part:" .. partId) end
	table.sort(keys)
	return keys
end

function RecoveryPartLoopService.new(options: any)
	assert(type(options) == "table", "options required")
	assert(type(options.recoveryDiscoveryIntegration) == "table"
		and type(options.recoveryDiscoveryIntegration.registerCommittedRecovery) == "function"
		and type(options.recoveryDiscoveryIntegration.getRegistration) == "function"
		and type(options.recoveryDiscoveryIntegration.beginInspection) == "function"
		and type(options.recoveryDiscoveryIntegration.performInspectionAction) == "function"
		and type(options.recoveryDiscoveryIntegration.getInspectionView) == "function", "recoveryDiscoveryIntegration required")
	assert(type(options.inspectionService) == "table"
		and type(options.inspectionService.setBeforeActionCommit) == "function", "inspectionService required")
	assert(type(options.provenanceLedgerService) == "table"
		and type(options.provenanceLedgerService.append) == "function"
		and type(options.provenanceLedgerService.appendDiscoveryBundle) == "function", "provenanceLedgerService required")
	assert(type(options.partRemovalService) == "table"
		and type(options.partRemovalService.removePart) == "function"
		and type(options.partRemovalService.getCommittedWriteSet) == "function", "partRemovalService required")
	assert(type(options.contentRegistry) == "table"
		and type(options.contentRegistry.parts) == "table", "contentRegistry required")

	local self = setmetatable({}, RecoveryPartLoopService)
	self._integration = options.recoveryDiscoveryIntegration
	self._inspection = options.inspectionService
	self._ledger = options.provenanceLedgerService
	self._partRemoval = options.partRemovalService
	self._contentRegistry = options.contentRegistry
	self._clock = options.clock or os.time
	self._operationIdFactory = options.operationIdFactory or IdService.newOperationId
	self._recoveriesById = {}
	self._vehicleToRecoveryId = {}
	self._partToRecoveryId = {}
	self._deliveryOperations = {}
	self._inspectionOperations = {}
	self._activeLocks = {}

	local hookRegistration = self._inspection:setBeforeActionCommit(function(context: any)
		return self:_beforeInspectionActionCommit(context)
	end)
	assert(hookRegistration.ok, "inspection action hook must register exactly once")
	return self
end

function RecoveryPartLoopService:_acquire(keys: {string}): boolean
	for _, key in keys do
		if self._activeLocks[key] then return false end
	end
	for _, key in keys do self._activeLocks[key] = true end
	return true
end

function RecoveryPartLoopService:_release(keys: {string})
	for _, key in keys do self._activeLocks[key] = nil end
end

function RecoveryPartLoopService:_aggregateForVehicle(vehicleId: string)
	local recoveryId = self._vehicleToRecoveryId[vehicleId]
	local aggregate = recoveryId and self._recoveriesById[recoveryId]
	if aggregate == nil then return Result.err(ErrorCodes.NOT_FOUND, "error.recovery_part_loop.vehicle") end
	return Result.ok(aggregate)
end

function RecoveryPartLoopService:_authorizeStored(playerUserId: number, vehicleId: string)
	if not positiveUserId(playerUserId) or not Id.isUniqueId(vehicleId, "veh") then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.recovery_part_loop.inspection")
	end
	local aggregateResult = self:_aggregateForVehicle(vehicleId)
	if not aggregateResult.ok then return aggregateResult end
	local aggregate = aggregateResult.value
	if aggregate.vehicleRecord.ownerUserId ~= playerUserId then
		return Result.err(ErrorCodes.UNAUTHORIZED, "error.recovery_part_loop.owner")
	end
	if aggregate.vehicleRecord.state ~= RecoveryPartLoopConfig.DeliveryToState then
		return Result.err(ErrorCodes.INVALID_STATE, "error.recovery_part_loop.not_delivered")
	end
	return aggregateResult
end

function RecoveryPartLoopService:registerCommittedRecovery(recovery: any)
	local validation = RecoveryResultValidator.validate(recovery)
	if not validation.ok then return validation end
	local fingerprint = canonical(recovery)
	local previous = self._recoveriesById[recovery.auditId]
	if previous ~= nil then
		if previous.fingerprint ~= fingerprint then
			return Result.err(ErrorCodes.CONFLICT, "error.recovery_part_loop.operation_reused")
		end
		local registration = self._integration:getRegistration(recovery.auditId)
		if not registration.ok then return registration end
		return success(registration.value, true)
	end
	if self._vehicleToRecoveryId[recovery.vehicleRecord.uid] ~= nil then
		return Result.err(ErrorCodes.CONFLICT, "error.recovery_part_loop.vehicle_collision")
	end
	for _, partId in recovery.partRecordIds do
		if self._partToRecoveryId[partId] ~= nil then
			return Result.err(ErrorCodes.CONFLICT, "error.recovery_part_loop.part_collision")
		end
	end

	local lockKeys = lockKeysForRecovery(recovery)
	if not self:_acquire(lockKeys) then
		return Result.err(ErrorCodes.CONFLICT, "error.recovery_part_loop.registration_locked")
	end
	local callOk, outcome = pcall(function()
		local registration = self._integration:registerCommittedRecovery(recovery)
		if not registration.ok then return registration end
		local partsById = {}
		for _, partRecord in recovery.partRecords do partsById[partRecord.uid] = copy(partRecord) end
		self._recoveriesById[recovery.auditId] = {
			fingerprint = fingerprint,
			recoveryId = recovery.auditId,
			ownerUserId = recovery.playerUserId,
			vehicleRecord = copy(recovery.vehicleRecord),
			partRecordsById = partsById,
		}
		self._vehicleToRecoveryId[recovery.vehicleRecord.uid] = recovery.auditId
		for _, partId in recovery.partRecordIds do self._partToRecoveryId[partId] = recovery.auditId end
		return success(registration.value, registration.replayed)
	end)
	self:_release(lockKeys)
	if not callOk or type(outcome) ~= "table" or type(outcome.ok) ~= "boolean" then
		return Result.err(ErrorCodes.INTERNAL_FAILURE, "error.recovery_part_loop.registration_exception")
	end
	return outcome
end

function RecoveryPartLoopService:completeDelivery(request: any)
	if not exactFields(request, DELIVERY_REQUEST_KEYS, 4)
		or not Id.isOperationId(request.operationId)
		or not positiveUserId(request.actorUserId)
		or not Id.isOperationId(request.recoveryId)
		or not Id.isUniqueId(request.vehicleId, "veh") then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.recovery_part_loop.delivery_request")
	end
	local requestFingerprint = canonical(request)
	local previous = self._deliveryOperations[request.operationId]
	if previous ~= nil then
		if previous.requestFingerprint ~= requestFingerprint then
			return Result.err(ErrorCodes.CONFLICT, "error.recovery_part_loop.delivery_operation_reused")
		end
		return success(previous.receipt, true)
	end
	local aggregate = self._recoveriesById[request.recoveryId]
	if aggregate == nil or aggregate.vehicleRecord.uid ~= request.vehicleId then
		return Result.err(ErrorCodes.NOT_FOUND, "error.recovery_part_loop.delivery_recovery")
	end
	if aggregate.ownerUserId ~= request.actorUserId or aggregate.vehicleRecord.ownerUserId ~= request.actorUserId then
		return Result.err(ErrorCodes.UNAUTHORIZED, "error.recovery_part_loop.delivery_owner")
	end
	local lockKeys = { "operation:" .. request.operationId, "vehicle:" .. request.vehicleId }
	table.sort(lockKeys)
	if not self:_acquire(lockKeys) then
		return Result.err(ErrorCodes.CONFLICT, "error.recovery_part_loop.delivery_locked")
	end
	local callOk, outcome = pcall(function()
		if aggregate.vehicleRecord.state ~= RecoveryPartLoopConfig.DeliveryFromState
			or not VehicleTypes.canTransition(aggregate.vehicleRecord.state, RecoveryPartLoopConfig.DeliveryToState) then
			return Result.err(ErrorCodes.INVALID_STATE, "error.recovery_part_loop.delivery_state")
		end
		local clockOk, now = pcall(self._clock)
		if not clockOk or not ValueValidator.isNonNegativeInteger(now) then
			return Result.err(ErrorCodes.INTERNAL_FAILURE, "error.recovery_part_loop.clock")
		end
		local deliveredVehicle = copy(aggregate.vehicleRecord)
		deliveredVehicle.state = RecoveryPartLoopConfig.DeliveryToState
		deliveredVehicle.updatedAt = math.max(deliveredVehicle.updatedAt, now)
		local vehicleValidation = VehicleRecordValidator.validate(deliveredVehicle)
		if not vehicleValidation.ok then return vehicleValidation end
		local receipt = {
			schemaVersion = RecoveryPartLoopTypes.DELIVERY_RECEIPT_SCHEMA_VERSION,
			operationId = request.operationId,
			recoveryId = request.recoveryId,
			vehicleId = request.vehicleId,
			ownerUserId = request.actorUserId,
			state = deliveredVehicle.state,
			completedAt = now,
		}
		local receiptValidation = DeliveryReceiptValidator.validate(receipt)
		if not receiptValidation.ok then return receiptValidation end
		aggregate.vehicleRecord = deliveredVehicle
		self._deliveryOperations[request.operationId] = {
			requestFingerprint = requestFingerprint,
			receipt = copy(receipt),
		}
		return success(receipt)
	end)
	self:_release(lockKeys)
	if not callOk or type(outcome) ~= "table" or type(outcome.ok) ~= "boolean" then
		return Result.err(ErrorCodes.INTERNAL_FAILURE, "error.recovery_part_loop.delivery_exception")
	end
	return outcome
end

function RecoveryPartLoopService:_nextOperationId()
	local operationOk, operationId = pcall(self._operationIdFactory)
	if not operationOk or not Id.isOperationId(operationId) then
		return Result.err(ErrorCodes.INTERNAL_FAILURE, "error.recovery_part_loop.operation_id")
	end
	return Result.ok(operationId)
end

function RecoveryPartLoopService:_beforeInspectionActionCommit(context: any)
	if not exactFields(context, ACTION_CONTEXT_KEYS, 6)
		or not positiveUserId(context.playerUserId)
		or not Id.isUniqueId(context.vehicleId, "veh")
		or not Id.isOperationId(context.recoveryAuditId)
		or not Id.isDefinitionId(context.actionDefinitionId)
		or not ValueValidator.isNonNegativeInteger(context.currentRevision)
		or context.nextRevision ~= context.currentRevision + 1 then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.recovery_part_loop.action_context")
	end
	local aggregateResult = self:_authorizeStored(context.playerUserId, context.vehicleId)
	if not aggregateResult.ok then return aggregateResult end
	local aggregate = aggregateResult.value
	if aggregate.recoveryId ~= context.recoveryAuditId then
		return Result.err(ErrorCodes.CONFLICT, "error.recovery_part_loop.action_recovery")
	end
	local actionKey = tostring(context.playerUserId) .. ":" .. context.vehicleId .. ":" .. context.actionDefinitionId
	local actionFingerprint = canonical(context)
	local previous = self._inspectionOperations[actionKey]
	if previous ~= nil then
		if previous.actionFingerprint ~= actionFingerprint then
			return Result.err(ErrorCodes.CONFLICT, "error.recovery_part_loop.action_reused")
		end
		return success(true, true)
	end

	local isVehicleDiscovery = context.actionDefinitionId == RecoveryPartLoopConfig.VehicleDiscoveryActionDefinitionId
	local isPartDiscovery = context.actionDefinitionId == RecoveryPartLoopConfig.PartDiscoveryActionDefinitionId
	if not isVehicleDiscovery and not isPartDiscovery then return Result.ok(true) end
	local operationResult = self:_nextOperationId()
	if not operationResult.ok then return operationResult end
	local operationId = operationResult.value
	local lockKeys = { "vehicle:" .. context.vehicleId }
	if isPartDiscovery then
		for _, partId in aggregate.vehicleRecord.installedPartIds do table.insert(lockKeys, "part:" .. partId) end
	end
	table.sort(lockKeys)
	if not self:_acquire(lockKeys) then
		return Result.err(ErrorCodes.CONFLICT, "error.recovery_part_loop.inspection_locked")
	end
	local callOk, outcome = pcall(function()
		if isVehicleDiscovery then
			local appended = self._ledger:append(aggregate.vehicleRecord, {
				operationId = operationId,
				eventDefinitionId = ProvenanceTypes.EventDefinitionIds.Discovered,
				actorUserId = context.playerUserId,
				expectedOwnerUserId = context.playerUserId,
				discoveryDefinitionId = context.actionDefinitionId,
			})
			if not appended.ok then return appended end
			aggregate.vehicleRecord = copy(appended.value.record)
		else
			local partRecords = {}
			for _, partId in aggregate.vehicleRecord.installedPartIds do
				local partRecord = aggregate.partRecordsById[partId]
				if partRecord == nil then
					return Result.err(ErrorCodes.CONFLICT, "error.recovery_part_loop.part_missing")
				end
				local definition = self._contentRegistry.parts[partRecord.definitionId]
				if definition == nil then return Result.err(ErrorCodes.NOT_FOUND, "error.recovery_part_loop.part_definition") end
				local partValidation = PartRecordValidator.validateAgainstDefinition(partRecord, definition)
				if not partValidation.ok then return partValidation end
				table.insert(partRecords, partRecord)
			end
			local discovered = self._ledger:appendDiscoveryBundle(aggregate.vehicleRecord, partRecords, {
				operationId = operationId,
				actorUserId = context.playerUserId,
				expectedOwnerUserId = context.playerUserId,
				discoveryDefinitionId = context.actionDefinitionId,
				relatedVehicleId = context.vehicleId,
			})
			if not discovered.ok then return discovered end
			for _, partRecord in discovered.value.partRecords do
				aggregate.partRecordsById[partRecord.uid] = copy(partRecord)
			end
		end
		self._inspectionOperations[actionKey] = {
			actionFingerprint = actionFingerprint,
			operationId = operationId,
		}
		return Result.ok(true)
	end)
	self:_release(lockKeys)
	if not callOk or type(outcome) ~= "table" or type(outcome.ok) ~= "boolean" then
		return Result.err(ErrorCodes.INTERNAL_FAILURE, "error.recovery_part_loop.inspection_exception")
	end
	return outcome
end

function RecoveryPartLoopService:_currentizeInspectionResult(outcome: any, aggregate: any)
	if type(outcome) ~= "table" or type(outcome.ok) ~= "boolean" or not outcome.ok then return outcome end
	local payload = copy(outcome.value)
	local components = payload.view and payload.view.known and payload.view.known.components or nil
	if components ~= nil then
		for index, component in components do
			local currentPartId = aggregate.vehicleRecord.installedPartIds[component.slotDefinitionId]
			if currentPartId == nil then
				components[index] = {
					slotDefinitionId = component.slotDefinitionId,
					categoryDefinitionId = component.categoryDefinitionId,
					present = false,
				}
			elseif component.itemInstanceId ~= currentPartId then
				return Result.err(ErrorCodes.CONFLICT, "error.recovery_part_loop.projection_link")
			else
				local partRecord = aggregate.partRecordsById[currentPartId]
				if partRecord == nil then
					return Result.err(ErrorCodes.CONFLICT, "error.recovery_part_loop.projection_part")
				end
				if component.mechanicalHealth ~= nil then component.mechanicalHealth = partRecord.mechanicalHealth end
			end
		end
	end
	return success(payload, outcome.replayed)
end

function RecoveryPartLoopService:beginInspection(playerUserId: number, vehicleId: string)
	local authorization = self:_authorizeStored(playerUserId, vehicleId)
	if not authorization.ok then return authorization end
	return self:_currentizeInspectionResult(
		self._integration:beginInspection(playerUserId, vehicleId),
		authorization.value
	)
end

function RecoveryPartLoopService:performInspectionAction(playerUserId: number, vehicleId: string, actionDefinitionId: string)
	local authorization = self:_authorizeStored(playerUserId, vehicleId)
	if not authorization.ok then return authorization end
	return self:_currentizeInspectionResult(
		self._integration:performInspectionAction(playerUserId, vehicleId, actionDefinitionId),
		authorization.value
	)
end

function RecoveryPartLoopService:getInspectionView(playerUserId: number, vehicleId: string)
	local authorization = self:_authorizeStored(playerUserId, vehicleId)
	if not authorization.ok then return authorization end
	return self:_currentizeInspectionResult(
		self._integration:getInspectionView(playerUserId, vehicleId),
		authorization.value
	)
end

function RecoveryPartLoopService:removePart(request: any)
	if not exactFields(request, REMOVAL_REQUEST_KEYS, 5)
		or not Id.isOperationId(request.operationId)
		or not positiveUserId(request.actorUserId)
		or not Id.isUniqueId(request.vehicleId, "veh")
		or not Id.isUniqueId(request.partId, "part")
		or not Id.isDefinitionId(request.slotDefinitionId) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.recovery_part_loop.removal_request")
	end
	local aggregateResult = self:_authorizeStored(request.actorUserId, request.vehicleId)
	if not aggregateResult.ok then return aggregateResult end
	local aggregate = aggregateResult.value
	local partRecord = aggregate.partRecordsById[request.partId]
	if partRecord == nil then return Result.err(ErrorCodes.NOT_FOUND, "error.recovery_part_loop.part") end
	local lockKeys = { "vehicle:" .. request.vehicleId, "part:" .. request.partId }
	table.sort(lockKeys)
	if not self:_acquire(lockKeys) then
		return Result.err(ErrorCodes.CONFLICT, "error.recovery_part_loop.removal_locked")
	end
	local callOk, outcome = pcall(function()
		local removed = self._partRemoval:removePart(request, aggregate.vehicleRecord, partRecord)
		if not removed.ok then return removed end
		local writeSet = self._partRemoval:getCommittedWriteSet(request.operationId)
		if not writeSet.ok then return writeSet end
		aggregate.vehicleRecord = copy(writeSet.value.vehicleRecord)
		aggregate.partRecordsById[writeSet.value.partRecord.uid] = copy(writeSet.value.partRecord)
		return success(removed.value, removed.replayed)
	end)
	self:_release(lockKeys)
	if not callOk or type(outcome) ~= "table" or type(outcome.ok) ~= "boolean" then
		return Result.err(ErrorCodes.INTERNAL_FAILURE, "error.recovery_part_loop.removal_exception")
	end
	return outcome
end

function RecoveryPartLoopService:getServerState(vehicleId: string)
	if not Id.isUniqueId(vehicleId, "veh") then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.recovery_part_loop.vehicle_id")
	end
	local aggregateResult = self:_aggregateForVehicle(vehicleId)
	if not aggregateResult.ok then return aggregateResult end
	local aggregate = aggregateResult.value
	local partRecords = {}
	for _, partRecord in aggregate.partRecordsById do table.insert(partRecords, copy(partRecord)) end
	table.sort(partRecords, function(first, second) return first.uid < second.uid end)
	return success({
		recoveryId = aggregate.recoveryId,
		vehicleRecord = aggregate.vehicleRecord,
		partRecords = partRecords,
	})
end

return RecoveryPartLoopService
