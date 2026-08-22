--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local CustodyJournalConfig = require(Shared.Config.CustodyJournalConfig)
local CustodyJournalTypes = require(Shared.Types.CustodyJournalTypes)
local DeepFreeze = require(Shared.Util.DeepFreeze)
local ErrorCodes = require(Shared.Util.ErrorCodes)
local Id = require(Shared.Util.Id)
local Result = require(Shared.Util.Result)
local ValueValidator = require(Shared.Validation.ValueValidator)
local CustodyJournalValidator = require(Shared.Validation.CustodyJournalValidator)
local CustodyWriteSetValidator = require(Shared.Validation.CustodyWriteSetValidator)

local MemoryCustodyJournalAdapter = {}
MemoryCustodyJournalAdapter.__index = MemoryCustodyJournalAdapter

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

local function protected(value: any, replayed: boolean?)
	local outcome = Result.ok(DeepFreeze.copy(value))
	if replayed then outcome.replayed = true end
	return outcome
end

function MemoryCustodyJournalAdapter.new(options: any?)
	assert(options == nil or type(options) == "table", "options must be a table")
	local maximum = options and options.maxEntries or CustodyJournalConfig.MaxEntries
	local maximumPending = options and options.maxPendingEntries or math.min(CustodyJournalConfig.MaxPendingEntries, maximum)
	assert(ValueValidator.isNonNegativeInteger(maximum) and maximum >= 1 and maximum <= CustodyJournalConfig.MaxEntries, "valid maxEntries required")
	assert(ValueValidator.isNonNegativeInteger(maximumPending)
		and maximumPending >= 1
		and maximumPending <= maximum
		and maximumPending <= CustodyJournalConfig.MaxPendingEntries, "valid maxPendingEntries required")
	local self = setmetatable({}, MemoryCustodyJournalAdapter)
	self._clock = options and options.clock or os.time
	self._maxEntries = maximum
	self._maxPendingEntries = maximumPending
	self._entries = {}
	self._entryCount = 0
	self._pendingCount = 0
	return self
end

function MemoryCustodyJournalAdapter:_now(minimum: number)
	local ok, value = pcall(self._clock)
	if not ok or not ValueValidator.isNonNegativeInteger(value) then
		return Result.err(ErrorCodes.INTERNAL_FAILURE, "error.custody_journal.clock")
	end
	return Result.ok(math.max(minimum, value))
end

function MemoryCustodyJournalAdapter:stage(writeSet: any)
	local validation = CustodyWriteSetValidator.validate(writeSet)
	if not validation.ok then return validation end
	local existing = self._entries[writeSet.operationId]
	if existing ~= nil then
		if canonical(existing.writeSet) ~= canonical(writeSet) then
			return Result.err(ErrorCodes.CONFLICT, "error.custody_journal.operation_reused")
		end
		return protected(existing, true)
	end
	if self._entryCount >= self._maxEntries then
		return Result.err(ErrorCodes.INVALID_STATE, "error.custody_journal.capacity")
	end
	if self._pendingCount >= self._maxPendingEntries then
		return Result.err(ErrorCodes.INVALID_STATE, "error.custody_journal.pending_capacity")
	end
	local now = self:_now(writeSet.preparedAt)
	if not now.ok then return now end
	local entry = {
		schemaVersion = CustodyJournalTypes.CURRENT_SCHEMA_VERSION,
		operationId = writeSet.operationId,
		status = CustodyJournalTypes.Statuses.Pending,
		writeSet = copy(writeSet),
		stagedAt = now.value,
		committedAt = nil,
	}
	local entryValidation = CustodyJournalValidator.validate(entry)
	if not entryValidation.ok then return entryValidation end
	self._entries[entry.operationId] = copy(entry)
	self._entryCount += 1
	self._pendingCount += 1
	return protected(entry)
end

function MemoryCustodyJournalAdapter:validateHydration(entry: any)
	local validation = CustodyJournalValidator.validate(entry)
	if not validation.ok then return validation end
	local existing = self._entries[entry.operationId]
	if existing ~= nil then
		if canonical(existing) ~= canonical(entry) then
			return Result.err(ErrorCodes.CONFLICT, "error.custody_journal.hydration_conflict")
		end
		return Result.ok({ replayed = true })
	end
	if self._entryCount >= self._maxEntries then
		return Result.err(ErrorCodes.INVALID_STATE, "error.custody_journal.capacity")
	end
	if entry.status == CustodyJournalTypes.Statuses.Pending
		and self._pendingCount >= self._maxPendingEntries then
		return Result.err(ErrorCodes.INVALID_STATE, "error.custody_journal.pending_capacity")
	end
	return Result.ok({ replayed = false })
end

function MemoryCustodyJournalAdapter:hydrate(entry: any)
	local preflight = self:validateHydration(entry)
	if not preflight.ok then return preflight end
	if preflight.value.replayed then return protected(self._entries[entry.operationId], true) end
	self._entries[entry.operationId] = copy(entry)
	self._entryCount += 1
	if entry.status == CustodyJournalTypes.Statuses.Pending then self._pendingCount += 1 end
	return protected(entry)
end

function MemoryCustodyJournalAdapter:markCommitted(operationId: string, expectedWriteSet: any)
	if not Id.isOperationId(operationId) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.custody_journal.operation")
	end
	local existing = self._entries[operationId]
	if existing == nil then return Result.err(ErrorCodes.NOT_FOUND, "error.custody_journal.missing") end
	local validation = CustodyWriteSetValidator.validate(expectedWriteSet)
	if not validation.ok then return validation end
	if expectedWriteSet.operationId ~= operationId
		or canonical(existing.writeSet) ~= canonical(expectedWriteSet) then
		return Result.err(ErrorCodes.CONFLICT, "error.custody_journal.commit_mismatch")
	end
	if existing.status == CustodyJournalTypes.Statuses.Committed then return protected(existing, true) end
	local now = self:_now(existing.stagedAt)
	if not now.ok then return now end
	local committed = copy(existing)
	committed.status = CustodyJournalTypes.Statuses.Committed
	committed.committedAt = now.value
	local validation = CustodyJournalValidator.validate(committed)
	if not validation.ok then return validation end
	self._entries[operationId] = copy(committed)
	self._pendingCount -= 1
	return protected(committed)
end

function MemoryCustodyJournalAdapter:get(operationId: string)
	if not Id.isOperationId(operationId) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.custody_journal.operation")
	end
	local entry = self._entries[operationId]
	if entry == nil then return Result.err(ErrorCodes.NOT_FOUND, "error.custody_journal.missing") end
	return protected(entry)
end

function MemoryCustodyJournalAdapter:listPending()
	local entries = {}
	for _, entry in self._entries do
		if entry.status == CustodyJournalTypes.Statuses.Pending then table.insert(entries, copy(entry)) end
	end
	table.sort(entries, function(first, second) return first.operationId < second.operationId end)
	return protected(entries)
end

return MemoryCustodyJournalAdapter
