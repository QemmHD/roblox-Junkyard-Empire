--!strict

local CustodyRecoveryLeaseConfig = require(script.Parent.Parent.Config.CustodyRecoveryLeaseConfig)
local CustodyRecoveryLeaseTypes = require(script.Parent.Parent.Types.CustodyRecoveryLeaseTypes)
local ErrorCodes = require(script.Parent.Parent.Util.ErrorCodes)
local Id = require(script.Parent.Parent.Util.Id)
local Result = require(script.Parent.Parent.Util.Result)
local ValueValidator = require(script.Parent.ValueValidator)

local CustodyRecoveryLeaseValidator = {}

local LEASE_KEYS = {
	schemaVersion = true,
	runId = true,
	epoch = true,
	acquiredAt = true,
	cancelRequested = true,
	cancelRequestedAt = true,
}

local CURSOR_KEYS = {
	schemaVersion = true,
	epoch = true,
	nextOperationId = true,
	lastCompletedOperationId = true,
	updatedAt = true,
}

local function hasOnlyKeys(value: any, allowed: {[string]: boolean}): boolean
	if type(value) ~= "table" then return false end
	for key in value do
		if type(key) ~= "string" or not allowed[key] then return false end
	end
	return true
end

local function validEpoch(value: any, allowZero: boolean): boolean
	return ValueValidator.isNonNegativeInteger(value)
		and value <= CustodyRecoveryLeaseConfig.MaxEpoch
		and (allowZero or value >= 1)
end

local function validOptionalOperationId(value: any): boolean
	return value == nil or Id.isOperationId(value)
end

function CustodyRecoveryLeaseValidator.validateLease(record: any)
	if not hasOnlyKeys(record, LEASE_KEYS)
		or record.schemaVersion ~= CustodyRecoveryLeaseTypes.CURRENT_SCHEMA_VERSION
		or not Id.isOperationId(record.runId)
		or not validEpoch(record.epoch, false)
		or not ValueValidator.isNonNegativeInteger(record.acquiredAt)
		or type(record.cancelRequested) ~= "boolean"
		or (record.cancelRequestedAt ~= nil and not ValueValidator.isNonNegativeInteger(record.cancelRequestedAt)) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.custody_recovery_lease.record")
	end
	if record.cancelRequested ~= (record.cancelRequestedAt ~= nil)
		or (record.cancelRequestedAt ~= nil and record.cancelRequestedAt < record.acquiredAt) then
		return Result.err(ErrorCodes.INVALID_STATE, "error.custody_recovery_lease.cancellation")
	end
	return Result.ok(record)
end

function CustodyRecoveryLeaseValidator.validateCursor(record: any)
	if not hasOnlyKeys(record, CURSOR_KEYS)
		or record.schemaVersion ~= CustodyRecoveryLeaseTypes.CURRENT_SCHEMA_VERSION
		or not validEpoch(record.epoch, true)
		or not validOptionalOperationId(record.nextOperationId)
		or not validOptionalOperationId(record.lastCompletedOperationId)
		or not ValueValidator.isNonNegativeInteger(record.updatedAt) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.custody_recovery_lease.cursor")
	end
	if record.epoch == 0 and (record.nextOperationId ~= nil
		or record.lastCompletedOperationId ~= nil
		or record.updatedAt ~= 0) then
		return Result.err(ErrorCodes.INVALID_STATE, "error.custody_recovery_lease.initial_cursor")
	end
	return Result.ok(record)
end

return table.freeze(CustodyRecoveryLeaseValidator)
