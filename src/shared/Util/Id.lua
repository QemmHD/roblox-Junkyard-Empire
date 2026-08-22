--!strict

local Id = {}

local function isLowerHex(value: string): boolean
	return #value > 0 and string.match(value, "^[0-9a-f]+$") ~= nil
end

function Id.isDefinitionId(value: any): boolean
	return type(value) == "string"
		and #value >= 3
		and #value <= 64
		and string.match(value, "^[a-z][a-z0-9_]*$") ~= nil
end

function Id.isLocalizationKey(value: any): boolean
	return type(value) == "string"
		and #value >= 5
		and #value <= 96
		and string.match(value, "^[a-z][a-z0-9_]*%.[a-z][a-z0-9_.]*$") ~= nil
end

function Id.isProfileId(value: any): boolean
	if type(value) ~= "string" then
		return false
	end
	local userId = string.match(value, "^profile_([0-9]+)$")
	return userId ~= nil and tonumber(userId) ~= nil and (tonumber(userId) :: number) > 0
end

function Id.isUniqueId(value: any, expectedPrefix: string?): boolean
	if type(value) ~= "string" then
		return false
	end

	local prefix, body = string.match(value, "^([a-z][a-z0-9_]*)_(.+)$")
	if prefix == nil or body == nil or (expectedPrefix ~= nil and prefix ~= expectedPrefix) then
		return false
	end

	if #body ~= 36
		or string.sub(body, 9, 9) ~= "-"
		or string.sub(body, 14, 14) ~= "-"
		or string.sub(body, 19, 19) ~= "-"
		or string.sub(body, 24, 24) ~= "-" then
		return false
	end

	local compact = string.gsub(body, "%-", "")
	return #compact == 32 and isLowerHex(compact)
end

function Id.isOperationId(value: any): boolean
	return Id.isUniqueId(value, "op")
end

function Id.isSessionId(value: any): boolean
	return Id.isUniqueId(value, "session")
end

function Id.isAnalyticsEventName(value: any): boolean
	return Id.isDefinitionId(value)
end

return table.freeze(Id)
