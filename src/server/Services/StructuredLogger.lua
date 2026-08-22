--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local ErrorCodes = require(Shared.Util.ErrorCodes)
local Result = require(Shared.Util.Result)

local StructuredLogger = {}
StructuredLogger.__index = StructuredLogger

local allowedLevels = {
	info = true,
	warn = true,
	error = true,
}

local function sanitizeContext(context: any): {[string]: any}
	local sanitized = {}
	if type(context) ~= "table" then
		return sanitized
	end
	for key, value in context do
		if type(key) == "string" and #key <= 64
			and (type(value) == "string" or type(value) == "number" or type(value) == "boolean") then
			sanitized[key] = value
		end
	end
	return sanitized
end

function StructuredLogger.new(sink: ((any) -> ())?)
	local self = setmetatable({}, StructuredLogger)
	self._sink = sink
	return self
end

function StructuredLogger:write(level: string, code: string, message: string, context: any?)
	if not allowedLevels[level] or not ErrorCodes.isKnown(code) or type(message) ~= "string" then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.log.malformed")
	end

	local record = {
		level = level,
		code = code,
		message = message,
		context = sanitizeContext(context),
	}

	if self._sink then
		local ok = pcall(self._sink, record)
		if not ok then
			return Result.err(ErrorCodes.INTERNAL_FAILURE, "error.log.sink")
		end
	end

	return Result.ok(record)
end

function StructuredLogger.toClientFailure(failure: any)
	if type(failure) ~= "table" or failure.ok ~= false or not ErrorCodes.isKnown(failure.code) then
		return Result.err(ErrorCodes.INTERNAL_FAILURE, "error.internal")
	end
	return Result.err(failure.code, failure.messageKey)
end

return StructuredLogger

