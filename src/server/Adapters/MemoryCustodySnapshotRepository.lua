--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local CustodySnapshotConfig = require(Shared.Config.CustodySnapshotConfig)
local CanonicalValue = require(Shared.Util.CanonicalValue)
local DeepFreeze = require(Shared.Util.DeepFreeze)
local ErrorCodes = require(Shared.Util.ErrorCodes)
local Id = require(Shared.Util.Id)
local Result = require(Shared.Util.Result)
local ValueValidator = require(Shared.Validation.ValueValidator)
local CustodySnapshotValidator = require(Shared.Validation.CustodySnapshotValidator)

local MemoryCustodySnapshotRepository = {}
MemoryCustodySnapshotRepository.__index = MemoryCustodySnapshotRepository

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

function MemoryCustodySnapshotRepository.new(options: any?)
	assert(options == nil or type(options) == "table", "options must be a table")
	local maximum = options and options.maxSnapshots or CustodySnapshotConfig.MaxSnapshots
	assert(ValueValidator.isNonNegativeInteger(maximum)
		and maximum >= 1
		and maximum <= CustodySnapshotConfig.MaxSnapshots, "valid maxSnapshots required")
	local self = setmetatable({}, MemoryCustodySnapshotRepository)
	self._maxSnapshots = maximum
	self._snapshots = {}
	self._count = 0
	return self
end

function MemoryCustodySnapshotRepository:save(snapshot: any)
	local validation = CustodySnapshotValidator.validate(snapshot)
	if not validation.ok then return validation end
	local existing = self._snapshots[snapshot.operationId]
	if existing ~= nil then
		if not CanonicalValue.equals(existing, snapshot) then
			return Result.err(ErrorCodes.CONFLICT, "error.custody_snapshot.operation_reused")
		end
		return protected(existing, true)
	end
	if self._count >= self._maxSnapshots then
		return Result.err(ErrorCodes.INVALID_STATE, "error.custody_snapshot.capacity")
	end
	self._snapshots[snapshot.operationId] = copy(snapshot)
	self._count += 1
	return protected(snapshot)
end

function MemoryCustodySnapshotRepository:load(operationId: string)
	if not Id.isOperationId(operationId) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.custody_snapshot.operation")
	end
	local snapshot = self._snapshots[operationId]
	if snapshot == nil then return Result.err(ErrorCodes.NOT_FOUND, "error.custody_snapshot.missing") end
	local validation = CustodySnapshotValidator.validate(snapshot)
	if not validation.ok then return validation end
	return protected(snapshot)
end

function MemoryCustodySnapshotRepository:listOperationIds()
	local operationIds = {}
	for operationId, snapshot in self._snapshots do
		if not Id.isOperationId(operationId) then
			return Result.err(ErrorCodes.INTERNAL_FAILURE, "error.custody_snapshot.index")
		end
		local validation = CustodySnapshotValidator.validate(snapshot)
		if not validation.ok then return validation end
		table.insert(operationIds, operationId)
	end
	table.sort(operationIds)
	return protected(operationIds)
end

function MemoryCustodySnapshotRepository:count(): number
	return self._count
end

return MemoryCustodySnapshotRepository
