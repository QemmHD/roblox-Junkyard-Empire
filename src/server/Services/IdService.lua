--!strict

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DeterministicRng = require(Shared.Util.DeterministicRng)

local IdService = {}

function IdService.newUniqueId(prefix: string): string
	assert(type(prefix) == "string"
		and #prefix >= 2
		and #prefix <= 12
		and string.match(prefix, "^[a-z][a-z0-9_]*$") ~= nil, "invalid unique ID prefix")
	return prefix .. "_" .. string.lower(HttpService:GenerateGUID(false))
end

function IdService.newDeterministicUniqueId(prefix: string, seed: number, namespace: string): string
	assert(type(prefix) == "string"
		and #prefix >= 2
		and #prefix <= 12
		and string.match(prefix, "^[a-z][a-z0-9_]*$") ~= nil, "invalid unique ID prefix")
	local rng = DeterministicRng.new(seed, namespace)
	return string.format(
		"%s_%08x-%04x-4%03x-8%03x-%06x%06x",
		prefix,
		rng:nextInteger(0, 0x7fffffff),
		rng:nextInteger(0, 0xffff),
		rng:nextInteger(0, 0xfff),
		rng:nextInteger(0, 0xfff),
		rng:nextInteger(0, 0xffffff),
		rng:nextInteger(0, 0xffffff)
	)
end

function IdService.newVehicleInstanceId(): string
	return IdService.newUniqueId("veh")
end

function IdService.newPartInstanceId(): string
	return IdService.newUniqueId("part")
end

function IdService.newOperationId(): string
	return IdService.newUniqueId("op")
end

function IdService.newHistoryEventId(): string
	return IdService.newUniqueId("history")
end

function IdService.newSessionId(): string
	return IdService.newUniqueId("session")
end

return table.freeze(IdService)
