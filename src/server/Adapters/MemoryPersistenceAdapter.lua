--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local ErrorCodes = require(Shared.Util.ErrorCodes)
local Id = require(Shared.Util.Id)
local Result = require(Shared.Util.Result)
local PlayerProfileValidator = require(Shared.Validation.PlayerProfileValidator)

local MemoryPersistenceAdapter = {}
MemoryPersistenceAdapter.__index = MemoryPersistenceAdapter

local function copy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local result = {}
	for key, child in value do
		result[copy(key)] = copy(child)
	end
	return result
end

function MemoryPersistenceAdapter.new()
	local self = setmetatable({}, MemoryPersistenceAdapter)
	self._profiles = {}
	self._sessions = {}
	return self
end

function MemoryPersistenceAdapter:acquireSession(profileId: string, sessionId: string)
	if not Id.isProfileId(profileId) or not Id.isSessionId(sessionId) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.persistence.session_identity")
	end
	local owner = self._sessions[profileId]
	if owner ~= nil and owner ~= sessionId then
		return Result.err(ErrorCodes.CONFLICT, "error.persistence.session_locked")
	end
	self._sessions[profileId] = sessionId
	return Result.ok(true)
end

function MemoryPersistenceAdapter:releaseSession(profileId: string, sessionId: string)
	if self._sessions[profileId] ~= sessionId then
		return Result.err(ErrorCodes.UNAUTHORIZED, "error.persistence.session_owner")
	end
	self._sessions[profileId] = nil
	return Result.ok(true)
end

function MemoryPersistenceAdapter:load(profileId: string, sessionId: string)
	if not Id.isProfileId(profileId) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.persistence.profile_id")
	end
	if self._sessions[profileId] ~= sessionId then
		return Result.err(ErrorCodes.UNAUTHORIZED, "error.persistence.session_owner")
	end
	return Result.ok(copy(self._profiles[profileId]))
end

function MemoryPersistenceAdapter:save(profile: any, sessionId: string)
	local validation = PlayerProfileValidator.validate(profile)
	if not validation.ok then
		return validation
	end
	if self._sessions[profile.profileId] ~= sessionId then
		return Result.err(ErrorCodes.UNAUTHORIZED, "error.persistence.session_owner")
	end
	self._profiles[profile.profileId] = copy(profile)
	return Result.ok(true)
end

return MemoryPersistenceAdapter
