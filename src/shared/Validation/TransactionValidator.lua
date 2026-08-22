--!strict

local TransactionTypes = require(script.Parent.Parent.Types.TransactionTypes)
local ErrorCodes = require(script.Parent.Parent.Util.ErrorCodes)
local Id = require(script.Parent.Parent.Util.Id)
local Result = require(script.Parent.Parent.Util.Result)
local ValueValidator = require(script.Parent.ValueValidator)

local TransactionValidator = {}

local REQUEST_KEYS = {
	operationId = true,
	transactionDefinitionId = true,
	intentDefinitionId = true,
	actorUserId = true,
	createdAt = true,
	payload = true,
}

local RECORD_KEYS = {
	schemaVersion = true,
	operationId = true,
	transactionDefinitionId = true,
	intentDefinitionId = true,
	actorUserId = true,
	status = true,
	requestFingerprint = true,
	startedAt = true,
	completedAt = true,
	resultCode = true,
	relatedVehicleId = true,
	relatedPartId = true,
	currencyDefinitionId = true,
	delta = true,
	balanceBefore = true,
	balanceAfter = true,
}

local function hasOnlyKeys(value: any, allowed: {[string]: boolean}): boolean
	if type(value) ~= "table" then return false end
	for key in value do
		if type(key) ~= "string" or not allowed[key] then return false end
	end
	return true
end

function TransactionValidator.validateRequest(request: any)
	if not hasOnlyKeys(request, REQUEST_KEYS) or not Id.isOperationId(request.operationId)
		or not Id.isDefinitionId(request.transactionDefinitionId)
		or not Id.isDefinitionId(request.intentDefinitionId)
		or not ValueValidator.isNonNegativeInteger(request.actorUserId) or request.actorUserId <= 0
		or not ValueValidator.isNonNegativeInteger(request.createdAt)
		or type(request.payload) ~= "table" or not ValueValidator.isSafeData(request.payload) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.transaction.malformed")
	end
	return Result.ok(request)
end

function TransactionValidator.validateRecord(record: any)
	if not hasOnlyKeys(record, RECORD_KEYS) or record.schemaVersion ~= TransactionTypes.CURRENT_SCHEMA_VERSION
		or not Id.isOperationId(record.operationId)
		or not Id.isDefinitionId(record.transactionDefinitionId)
		or not Id.isDefinitionId(record.intentDefinitionId)
		or not ValueValidator.isNonNegativeInteger(record.actorUserId) or record.actorUserId <= 0
		or not TransactionTypes.isStatus(record.status)
		or type(record.requestFingerprint) ~= "string" or #record.requestFingerprint < 1 or #record.requestFingerprint > 2048
		or not ValueValidator.isNonNegativeInteger(record.startedAt)
		or (record.completedAt ~= nil and (not ValueValidator.isNonNegativeInteger(record.completedAt) or record.completedAt < record.startedAt))
		or (record.resultCode ~= nil and (type(record.resultCode) ~= "string" or not ErrorCodes.isKnown(record.resultCode)))
		or (record.relatedVehicleId ~= nil and not Id.isUniqueId(record.relatedVehicleId, "veh"))
		or (record.relatedPartId ~= nil and not Id.isUniqueId(record.relatedPartId, "part"))
		or (record.currencyDefinitionId ~= nil and not Id.isDefinitionId(record.currencyDefinitionId))
		or (record.delta ~= nil and not ValueValidator.isFiniteNumber(record.delta))
		or (record.balanceBefore ~= nil and not ValueValidator.isNonNegativeInteger(record.balanceBefore))
		or (record.balanceAfter ~= nil and not ValueValidator.isNonNegativeInteger(record.balanceAfter)) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.transaction.record")
	end
	if record.status == TransactionTypes.Statuses.Pending then
		if record.completedAt ~= nil or record.resultCode ~= nil then
			return Result.err(ErrorCodes.VALIDATION_FAILED, "error.transaction.pending_record")
		end
	elseif record.completedAt == nil then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.transaction.completed_record")
	end
	if (record.balanceBefore == nil) ~= (record.balanceAfter == nil)
		or (record.delta ~= nil and record.balanceBefore ~= nil and record.balanceBefore + record.delta ~= record.balanceAfter) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.transaction.balance")
	end
	return Result.ok(record)
end

TransactionValidator.validate = TransactionValidator.validateRequest

return table.freeze(TransactionValidator)
