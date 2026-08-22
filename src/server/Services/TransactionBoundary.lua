--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local ErrorCodes = require(Shared.Util.ErrorCodes)
local Result = require(Shared.Util.Result)
local TransactionValidator = require(Shared.Validation.TransactionValidator)

local TransactionBoundary = {}
TransactionBoundary.__index = TransactionBoundary

export type Policy = {
	authorize: ((request: any) -> boolean)?,
	validatePreconditions: ((request: any) -> boolean)?,
}

function TransactionBoundary.new(options: any?)
	local self = setmetatable({}, TransactionBoundary)
	self._processed = {}
	self._onResult = options and options.onResult or nil
	return self
end

function TransactionBoundary:execute(request: any, policy: Policy?, handler: (any) -> any)
	local validation = TransactionValidator.validate(request)
	if not validation.ok then
		return validation
	end

	if self._processed[request.operationId] then
		return Result.err(ErrorCodes.DUPLICATE_OPERATION, "error.transaction.duplicate")
	end
	self._processed[request.operationId] = true

	if policy and policy.authorize then
		local ok, authorized = pcall(policy.authorize, request)
		if not ok then
			return Result.err(ErrorCodes.INTERNAL_FAILURE, "error.internal")
		end
		if not authorized then
			return Result.err(ErrorCodes.UNAUTHORIZED, "error.transaction.unauthorized")
		end
	end

	if policy and policy.validatePreconditions then
		local ok, validState = pcall(policy.validatePreconditions, request)
		if not ok then
			return Result.err(ErrorCodes.INTERNAL_FAILURE, "error.internal")
		end
		if not validState then
			return Result.err(ErrorCodes.INVALID_STATE, "error.transaction.precondition")
		end
	end

	local ok, outcome = pcall(handler, request)
	if not ok or type(outcome) ~= "table" or type(outcome.ok) ~= "boolean" then
		outcome = Result.err(ErrorCodes.INTERNAL_FAILURE, "error.internal")
	end

	if self._onResult then
		pcall(self._onResult, {
			operationId = request.operationId,
			transactionDefinitionId = request.transactionDefinitionId,
			actorUserId = request.actorUserId,
			ok = outcome.ok,
			code = if outcome.ok then nil else outcome.code,
		})
	end

	return outcome
end

return TransactionBoundary

