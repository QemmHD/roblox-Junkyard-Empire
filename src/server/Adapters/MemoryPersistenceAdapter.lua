--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local TransactionTypes = require(Shared.Types.TransactionTypes)
local ErrorCodes = require(Shared.Util.ErrorCodes)
local Id = require(Shared.Util.Id)
local Result = require(Shared.Util.Result)
local ValueValidator = require(Shared.Validation.ValueValidator)
local PartRecordValidator = require(Shared.Validation.PartRecordValidator)
local PlayerProfileValidator = require(Shared.Validation.PlayerProfileValidator)
local TransactionValidator = require(Shared.Validation.TransactionValidator)
local VehicleRecordValidator = require(Shared.Validation.VehicleRecordValidator)

local MemoryPersistenceAdapter = {}
MemoryPersistenceAdapter.__index = MemoryPersistenceAdapter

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

local function sameTransactionIdentity(first: any, second: any): boolean
	for _, fieldName in {
		"schemaVersion", "operationId", "transactionDefinitionId", "intentDefinitionId", "actorUserId",
		"requestFingerprint", "startedAt", "relatedVehicleId", "relatedPartId",
	} do
		if first[fieldName] ~= second[fieldName] then return false end
	end
	return true
end

local function profileUserId(profileId: string): number?
	local value = string.match(profileId, "^profile_([0-9]+)$")
	return if value then tonumber(value) else nil
end

function MemoryPersistenceAdapter.new()
	local self = setmetatable({}, MemoryPersistenceAdapter)
	self._profiles = {}
	self._vehicles = {}
	self._parts = {}
	self._transactions = {}
	self._sessions = {}
	return self
end

function MemoryPersistenceAdapter:_ownsSession(profileId: string, sessionId: string): boolean
	local lock = self._sessions[profileId]
	return lock ~= nil and lock.sessionId == sessionId
end

function MemoryPersistenceAdapter:acquireSession(profileId: string, sessionId: string, timestamp: number?)
	local now = timestamp or 0
	if not Id.isProfileId(profileId) or not Id.isSessionId(sessionId) or not ValueValidator.isNonNegativeInteger(now) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.persistence.session_identity")
	end
	local lock = self._sessions[profileId]
	if lock ~= nil and lock.sessionId ~= sessionId then
		return Result.err(ErrorCodes.CONFLICT, "error.persistence.session_locked")
	end
	self._sessions[profileId] = lock or { sessionId = sessionId, acquiredAt = now, heartbeatAt = now, profileVersion = 0 }
	return Result.ok(copy(self._sessions[profileId]))
end

function MemoryPersistenceAdapter:heartbeatSession(profileId: string, sessionId: string, timestamp: number)
	if not ValueValidator.isNonNegativeInteger(timestamp) or not self:_ownsSession(profileId, sessionId) then
		return Result.err(ErrorCodes.UNAUTHORIZED, "error.persistence.session_owner")
	end
	local lock = self._sessions[profileId]
	if timestamp < lock.heartbeatAt then return Result.err(ErrorCodes.CONFLICT, "error.persistence.heartbeat_stale") end
	lock.heartbeatAt = timestamp
	return Result.ok(copy(lock))
end

function MemoryPersistenceAdapter:releaseSession(profileId: string, sessionId: string)
	if not self:_ownsSession(profileId, sessionId) then
		return Result.err(ErrorCodes.UNAUTHORIZED, "error.persistence.session_owner")
	end
	self._sessions[profileId] = nil
	return Result.ok(true)
end

function MemoryPersistenceAdapter:load(profileId: string, sessionId: string)
	if not Id.isProfileId(profileId) then return Result.err(ErrorCodes.VALIDATION_FAILED, "error.persistence.profile_id") end
	if not self:_ownsSession(profileId, sessionId) then return Result.err(ErrorCodes.UNAUTHORIZED, "error.persistence.session_owner") end
	return Result.ok(copy(self._profiles[profileId]))
end

function MemoryPersistenceAdapter:save(profile: any, sessionId: string)
	local validation = PlayerProfileValidator.validate(profile)
	if not validation.ok then return validation end
	if not self:_ownsSession(profile.profileId, sessionId) then return Result.err(ErrorCodes.UNAUTHORIZED, "error.persistence.session_owner") end
	self._profiles[profile.profileId] = copy(profile)
	self._sessions[profile.profileId].profileVersion += 1
	return Result.ok(self._sessions[profile.profileId].profileVersion)
end

function MemoryPersistenceAdapter:loadVehicle(profileId: string, vehicleId: string, sessionId: string)
	if not self:_ownsSession(profileId, sessionId) then return Result.err(ErrorCodes.UNAUTHORIZED, "error.persistence.session_owner") end
	local record = self._vehicles[profileId] and self._vehicles[profileId][vehicleId]
	if record == nil then return Result.err(ErrorCodes.NOT_FOUND, "error.vehicle.not_found") end
	return Result.ok(copy(record))
end

function MemoryPersistenceAdapter:saveVehicle(profileId: string, record: any, sessionId: string)
	local validation = VehicleRecordValidator.validate(record)
	if not validation.ok then return validation end
	if not self:_ownsSession(profileId, sessionId) or record.ownerUserId ~= profileUserId(profileId) then
		return Result.err(ErrorCodes.UNAUTHORIZED, "error.persistence.record_owner")
	end
	self._vehicles[profileId] = self._vehicles[profileId] or {}
	self._vehicles[profileId][record.uid] = copy(record)
	return Result.ok(true)
end

function MemoryPersistenceAdapter:loadPart(profileId: string, partId: string, sessionId: string)
	if not self:_ownsSession(profileId, sessionId) then return Result.err(ErrorCodes.UNAUTHORIZED, "error.persistence.session_owner") end
	local record = self._parts[profileId] and self._parts[profileId][partId]
	if record == nil then return Result.err(ErrorCodes.NOT_FOUND, "error.part.not_found") end
	return Result.ok(copy(record))
end

function MemoryPersistenceAdapter:savePart(profileId: string, record: any, sessionId: string)
	local validation = PartRecordValidator.validate(record)
	if not validation.ok then return validation end
	if not self:_ownsSession(profileId, sessionId) or record.location.ownerUserId ~= profileUserId(profileId) then
		return Result.err(ErrorCodes.UNAUTHORIZED, "error.persistence.record_owner")
	end
	self._parts[profileId] = self._parts[profileId] or {}
	local existing = self._parts[profileId][record.uid]
	if existing then
		for _, fieldName in {
			"uid", "definitionId", "contentVersion", "categoryDefinitionId", "originalFloat",
			"wearSeed", "wearPatternSeed", "originalityType", "matchingNumbers",
			"originalVehicleId", "originalVehicleSerial", "createdAt",
		} do
			if existing[fieldName] ~= record[fieldName] then
				return Result.err(ErrorCodes.CONFLICT, "error.persistence.part_immutable")
			end
		end
	end
	self._parts[profileId][record.uid] = copy(record)
	return Result.ok(true)
end

function MemoryPersistenceAdapter:appendTransaction(profileId: string, record: any, sessionId: string)
	local validation = TransactionValidator.validateRecord(record)
	if not validation.ok then return validation end
	if not self:_ownsSession(profileId, sessionId) or record.actorUserId ~= profileUserId(profileId) then
		return Result.err(ErrorCodes.UNAUTHORIZED, "error.persistence.record_owner")
	end
	self._transactions[profileId] = self._transactions[profileId] or {}
	local existing = self._transactions[profileId][record.operationId]
	if existing then
		if canonical(existing) == canonical(record) then
			local replay = Result.ok(true)
			replay.replayed = true
			return replay
		end
		local normalCompletion = existing.status == TransactionTypes.Statuses.Pending
			and record.status ~= TransactionTypes.Statuses.Pending
		local custodyReconciliation = existing.status == TransactionTypes.Statuses.Failed
			and (existing.resultCode == ErrorCodes.PERSISTENCE_UNAVAILABLE
				or existing.resultCode == ErrorCodes.RECOVERY_REQUIRED)
			and record.status == TransactionTypes.Statuses.Committed
		local reconciliationProjectionMatches = custodyReconciliation
			and existing.currencyDefinitionId == record.currencyDefinitionId
			and existing.delta == record.delta
			and existing.balanceBefore == record.balanceBefore
			and existing.balanceAfter == record.balanceAfter
			and record.completedAt >= existing.completedAt
		if not sameTransactionIdentity(existing, record)
			or (not normalCompletion and not (custodyReconciliation and reconciliationProjectionMatches)) then
			return Result.err(ErrorCodes.CONFLICT, "error.persistence.transaction_conflict")
		end
	end
	self._transactions[profileId][record.operationId] = copy(record)
	return Result.ok(true)
end

function MemoryPersistenceAdapter:getTransaction(profileId: string, operationId: string, sessionId: string)
	if not self:_ownsSession(profileId, sessionId) then return Result.err(ErrorCodes.UNAUTHORIZED, "error.persistence.session_owner") end
	local record = self._transactions[profileId] and self._transactions[profileId][operationId]
	if record == nil then return Result.err(ErrorCodes.NOT_FOUND, "error.transaction.not_found") end
	return Result.ok(copy(record))
end

return MemoryPersistenceAdapter
