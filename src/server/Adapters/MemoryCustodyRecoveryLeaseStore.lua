--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local CustodyRecoveryLeaseConfig = require(Shared.Config.CustodyRecoveryLeaseConfig)
local CustodyRecoveryLeaseTypes = require(Shared.Types.CustodyRecoveryLeaseTypes)
local CanonicalValue = require(Shared.Util.CanonicalValue)
local DeepFreeze = require(Shared.Util.DeepFreeze)
local ErrorCodes = require(Shared.Util.ErrorCodes)
local Id = require(Shared.Util.Id)
local Result = require(Shared.Util.Result)
local ValueValidator = require(Shared.Validation.ValueValidator)
local CustodyRecoveryLeaseValidator = require(Shared.Validation.CustodyRecoveryLeaseValidator)

local MemoryCustodyRecoveryLeaseStore = {}
MemoryCustodyRecoveryLeaseStore.__index = MemoryCustodyRecoveryLeaseStore

local function copy(value: any): any
	if type(value) ~= "table" then return value end
	local result = {}
	for key, child in value do result[copy(key)] = copy(child) end
	return result
end

local function protected(value: any, replayed: boolean?)
	local outcome = Result.ok(DeepFreeze.copy(value))
	if replayed then outcome.replayed = true end
	return outcome
end

local function validTimestamp(value: any): boolean
	return ValueValidator.isNonNegativeInteger(value)
end

function MemoryCustodyRecoveryLeaseStore.new(options: any?)
	assert(options == nil or type(options) == "table", "options must be a table")
	local maxEpoch = options and options.maxEpoch or CustodyRecoveryLeaseConfig.MaxEpoch
	assert(ValueValidator.isNonNegativeInteger(maxEpoch)
		and maxEpoch >= 1
		and maxEpoch <= CustodyRecoveryLeaseConfig.MaxEpoch, "valid maxEpoch required")
	local self = setmetatable({}, MemoryCustodyRecoveryLeaseStore)
	self._maxEpoch = maxEpoch
	self._epoch = 0
	self._activeLease = nil
	self._cursor = {
		schemaVersion = CustodyRecoveryLeaseTypes.CURRENT_SCHEMA_VERSION,
		epoch = 0,
		nextOperationId = nil,
		lastCompletedOperationId = nil,
		updatedAt = 0,
	}
	return self
end

function MemoryCustodyRecoveryLeaseStore:_activeFor(runId: any, epoch: any)
	if not Id.isOperationId(runId)
		or not ValueValidator.isNonNegativeInteger(epoch)
		or epoch < 1
		or epoch > CustodyRecoveryLeaseConfig.MaxEpoch then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.custody_recovery_lease.token")
	end
	local active = self._activeLease
	if active == nil then
		return Result.err(ErrorCodes.NOT_FOUND, "error.custody_recovery_lease.inactive")
	end
	local validation = CustodyRecoveryLeaseValidator.validateLease(active)
	if not validation.ok then return validation end
	if active.runId ~= runId or active.epoch ~= epoch then
		return Result.err(ErrorCodes.CONFLICT, "error.custody_recovery_lease.stale_token")
	end
	return Result.ok(active)
end

function MemoryCustodyRecoveryLeaseStore:acquire(runId: string, timestamp: number)
	if not Id.isOperationId(runId) or not validTimestamp(timestamp) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.custody_recovery_lease.acquire")
	end
	if self._activeLease ~= nil then
		local validation = CustodyRecoveryLeaseValidator.validateLease(self._activeLease)
		if not validation.ok then return validation end
		return Result.err(ErrorCodes.CONFLICT, "error.custody_recovery_lease.active")
	end
	if self._epoch >= self._maxEpoch then
		return Result.err(ErrorCodes.INVALID_STATE, "error.custody_recovery_lease.epoch_exhausted")
	end
	local cursorValidation = CustodyRecoveryLeaseValidator.validateCursor(self._cursor)
	if not cursorValidation.ok then return cursorValidation end
	self._epoch += 1
	local record = {
		schemaVersion = CustodyRecoveryLeaseTypes.CURRENT_SCHEMA_VERSION,
		runId = runId,
		epoch = self._epoch,
		acquiredAt = math.max(timestamp, self._cursor.updatedAt),
		cancelRequested = false,
		cancelRequestedAt = nil,
	}
	local validation = CustodyRecoveryLeaseValidator.validateLease(record)
	if not validation.ok then return validation end
	self._activeLease = copy(record)
	return protected(record)
end

function MemoryCustodyRecoveryLeaseStore:getActiveLease()
	if self._activeLease == nil then
		return Result.err(ErrorCodes.NOT_FOUND, "error.custody_recovery_lease.inactive")
	end
	local validation = CustodyRecoveryLeaseValidator.validateLease(self._activeLease)
	if not validation.ok then return validation end
	return protected(self._activeLease)
end

function MemoryCustodyRecoveryLeaseStore:requestCancellation(runId: string, epoch: number, timestamp: number)
	if not validTimestamp(timestamp) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.custody_recovery_lease.cancellation_time")
	end
	local active = self:_activeFor(runId, epoch)
	if not active.ok then return active end
	if timestamp < active.value.acquiredAt then
		return Result.err(ErrorCodes.INVALID_STATE, "error.custody_recovery_lease.time_rewind")
	end
	if active.value.cancelRequested then return protected(active.value, true) end
	local updated = copy(active.value)
	updated.cancelRequested = true
	updated.cancelRequestedAt = timestamp
	local validation = CustodyRecoveryLeaseValidator.validateLease(updated)
	if not validation.ok then return validation end
	self._activeLease = copy(updated)
	return protected(updated)
end

function MemoryCustodyRecoveryLeaseStore:isCancellationRequested(runId: string, epoch: number)
	local active = self:_activeFor(runId, epoch)
	if not active.ok then return active end
	return Result.ok(active.value.cancelRequested)
end

function MemoryCustodyRecoveryLeaseStore:checkpoint(
	runId: string,
	epoch: number,
	nextOperationId: string?,
	lastCompletedOperationId: string?,
	timestamp: number
)
	local active = self:_activeFor(runId, epoch)
	if not active.ok then return active end
	if (nextOperationId ~= nil and not Id.isOperationId(nextOperationId))
		or (lastCompletedOperationId ~= nil and not Id.isOperationId(lastCompletedOperationId))
		or not validTimestamp(timestamp) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.custody_recovery_lease.checkpoint")
	end
	local currentValidation = CustodyRecoveryLeaseValidator.validateCursor(self._cursor)
	if not currentValidation.ok then return currentValidation end
	if timestamp < active.value.acquiredAt or timestamp < self._cursor.updatedAt then
		return Result.err(ErrorCodes.INVALID_STATE, "error.custody_recovery_lease.time_rewind")
	end
	local cursor = {
		schemaVersion = CustodyRecoveryLeaseTypes.CURRENT_SCHEMA_VERSION,
		epoch = epoch,
		nextOperationId = nextOperationId,
		lastCompletedOperationId = lastCompletedOperationId,
		updatedAt = timestamp,
	}
	local validation = CustodyRecoveryLeaseValidator.validateCursor(cursor)
	if not validation.ok then return validation end
	local replayed = CanonicalValue.equals(self._cursor, cursor)
	self._cursor = copy(cursor)
	return protected(cursor, replayed)
end

function MemoryCustodyRecoveryLeaseStore:getCursor()
	local validation = CustodyRecoveryLeaseValidator.validateCursor(self._cursor)
	if not validation.ok then return validation end
	return protected(self._cursor)
end

function MemoryCustodyRecoveryLeaseStore:release(runId: string, epoch: number)
	local active = self:_activeFor(runId, epoch)
	if not active.ok then return active end
	self._activeLease = nil
	return protected(active.value)
end

return MemoryCustodyRecoveryLeaseStore
