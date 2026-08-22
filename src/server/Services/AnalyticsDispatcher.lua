--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local BuildConfig = require(Shared.Config.BuildConfig)
local AnalyticsEventValidator = require(Shared.Validation.AnalyticsEventValidator)
local ErrorCodes = require(Shared.Util.ErrorCodes)
local Result = require(Shared.Util.Result)

local AnalyticsDispatcher = {}
AnalyticsDispatcher.__index = AnalyticsDispatcher

function AnalyticsDispatcher.new(sink: ((any) -> ())?, clock: (() -> number)?)
	local self = setmetatable({}, AnalyticsDispatcher)
	self._sink = sink
	self._clock = clock or os.time
	return self
end

function AnalyticsDispatcher:dispatch(eventInput: any)
	if type(eventInput) ~= "table" then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.analytics.input")
	end

	local event = {
		name = eventInput.name,
		version = eventInput.version,
		timestamp = self._clock(),
		userId = eventInput.userId,
		sessionId = eventInput.sessionId,
		buildVersion = BuildConfig.BuildVersion,
		properties = eventInput.properties or {},
	}

	local validation = AnalyticsEventValidator.validate(event)
	if not validation.ok then
		return validation
	end

	if self._sink then
		local ok = pcall(self._sink, event)
		if not ok then
			return Result.err(ErrorCodes.INTERNAL_FAILURE, "error.analytics.sink")
		end
	end

	return Result.ok(event)
end

return AnalyticsDispatcher

