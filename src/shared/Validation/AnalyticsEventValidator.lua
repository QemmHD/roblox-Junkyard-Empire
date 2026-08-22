--!strict

local AnalyticsConfig = require(script.Parent.Parent.Config.AnalyticsConfig)
local ErrorCodes = require(script.Parent.Parent.Util.ErrorCodes)
local Id = require(script.Parent.Parent.Util.Id)
local Result = require(script.Parent.Parent.Util.Result)
local ValueValidator = require(script.Parent.ValueValidator)

local AnalyticsEventValidator = {}

function AnalyticsEventValidator.validate(event: any)
	if type(event) ~= "table"
		or not Id.isAnalyticsEventName(event.name)
		or not ValueValidator.isNonNegativeInteger(event.version)
		or not ValueValidator.isNonNegativeInteger(event.timestamp)
		or (event.userId ~= nil and (not ValueValidator.isNonNegativeInteger(event.userId) or event.userId <= 0))
		or not Id.isSessionId(event.sessionId)
		or type(event.buildVersion) ~= "string" or #event.buildVersion < 1 or #event.buildVersion > 64
		or type(event.properties) ~= "table" then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.analytics.malformed")
	end

	local expectedVersion = AnalyticsConfig.EventVersions[event.name]
	if expectedVersion == nil then
		return Result.err(ErrorCodes.NOT_FOUND, "error.analytics.event_unknown")
	end
	if event.version ~= expectedVersion then
		return Result.err(ErrorCodes.UNKNOWN_EVENT_VERSION, "error.analytics.version")
	end

	local propertyCount = 0
	for propertyName, value in event.properties do
		propertyCount += 1
		if propertyCount > AnalyticsConfig.MaxProperties
			or not Id.isDefinitionId(propertyName)
			or type(value) == "table"
			or not ValueValidator.isSafeData(value)
			or (type(value) == "string" and #value > AnalyticsConfig.MaxStringLength) then
			return Result.err(ErrorCodes.VALIDATION_FAILED, "error.analytics.properties")
		end
	end

	return Result.ok(event)
end

return table.freeze(AnalyticsEventValidator)

