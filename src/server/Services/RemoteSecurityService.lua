--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local RateLimits = require(Shared.Net.RateLimits)
local ErrorCodes = require(Shared.Util.ErrorCodes)
local Result = require(Shared.Util.Result)
local ValueValidator = require(Shared.Validation.ValueValidator)
local RemoteIntentValidator = require(Shared.Validation.RemoteIntentValidator)

local RemoteSecurityService = {}
RemoteSecurityService.__index = RemoteSecurityService

function RemoteSecurityService.new(clock: (() -> number)?)
	local self = setmetatable({}, RemoteSecurityService)
	self._clock = clock or os.clock
	self._buckets = {}
	return self
end

function RemoteSecurityService:_consume(userId: number, intentName: string): boolean
	local limit = RateLimits[intentName]
	if limit == nil then
		return false
	end

	local key = tostring(userId) .. ":" .. intentName
	local now = self._clock()
	local bucket = self._buckets[key]
	if bucket == nil then
		bucket = { tokens = limit.capacity, lastUpdate = now }
		self._buckets[key] = bucket
	end

	local elapsed = math.max(0, now - bucket.lastUpdate)
	bucket.tokens = math.min(limit.capacity, bucket.tokens + elapsed * limit.refillPerSecond)
	bucket.lastUpdate = now
	if bucket.tokens < 1 then
		return false
	end

	bucket.tokens -= 1
	return true
end

function RemoteSecurityService:validateIntent(context: any, intentName: any, payload: any, policy: any?)
	if type(context) ~= "table"
		or not ValueValidator.isNonNegativeInteger(context.userId)
		or context.userId <= 0 then
		return Result.err(ErrorCodes.UNAUTHORIZED, "error.remote.context")
	end

	local validation = RemoteIntentValidator.validate(intentName, payload)
	if not validation.ok then
		return validation
	end

	if not self:_consume(context.userId, intentName) then
		return Result.err(ErrorCodes.RATE_LIMITED, "error.remote.rate_limited")
	end

	if policy and policy.authorize then
		local ok, authorized = pcall(policy.authorize, context, payload)
		if not ok then
			return Result.err(ErrorCodes.INTERNAL_FAILURE, "error.internal")
		end
		if not authorized then
			return Result.err(ErrorCodes.UNAUTHORIZED, "error.remote.unauthorized")
		end
	end

	if policy and policy.validateState then
		local ok, validState = pcall(policy.validateState, context, payload)
		if not ok then
			return Result.err(ErrorCodes.INTERNAL_FAILURE, "error.internal")
		end
		if not validState then
			return Result.err(ErrorCodes.INVALID_STATE, "error.remote.invalid_state")
		end
	end

	if policy and policy.validateContext then
		local ok, validContext = pcall(policy.validateContext, context, payload)
		if not ok then
			return Result.err(ErrorCodes.INTERNAL_FAILURE, "error.internal")
		end
		if not validContext then
			return Result.err(ErrorCodes.VALIDATION_FAILED, "error.remote.invalid_context")
		end
	end

	return Result.ok(validation.value)
end

return RemoteSecurityService

