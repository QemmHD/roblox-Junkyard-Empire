--!strict

local HttpService = game:GetService("HttpService")

local IdService = {}

function IdService.newUniqueId(prefix: string): string
	assert(type(prefix) == "string"
		and #prefix >= 2
		and #prefix <= 12
		and string.match(prefix, "^[a-z][a-z0-9_]*$") ~= nil, "invalid unique ID prefix")
	return prefix .. "_" .. string.lower(HttpService:GenerateGUID(false))
end

function IdService.newOperationId(): string
	return IdService.newUniqueId("op")
end

function IdService.newSessionId(): string
	return IdService.newUniqueId("session")
end

return table.freeze(IdService)
