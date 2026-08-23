--!strict

local HttpService = game:GetService("HttpService")

local ServerSeedService = {}
ServerSeedService.__index = ServerSeedService

function ServerSeedService.new()
	local self = setmetatable({}, ServerSeedService)
	self._counter = 0
	return self
end

function ServerSeedService:nextSeed(): number
	self._counter += 1
	local compact = string.gsub(HttpService:GenerateGUID(false), "%-", "")
	local high = tonumber(string.sub(compact, 1, 7), 16) or 1
	local low = tonumber(string.sub(compact, 9, 15), 16) or 1
	return ((high * 65_537 + low + self._counter * 104_729) % 2_147_483_646) + 1
end

return ServerSeedService
