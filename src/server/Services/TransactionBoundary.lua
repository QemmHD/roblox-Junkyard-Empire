--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local TransactionTypes = require(Shared.Types.TransactionTypes)
local ErrorCodes = require(Shared.Util.ErrorCodes)
local Result = require(Shared.Util.Result)
local TransactionValidator = require(Shared.Validation.TransactionValidator)

local TransactionBoundary = {}
TransactionBoundary.__index = TransactionBoundary

export type Policy = {
	authorize: ((request: any) -> boolean)?,
	validatePreconditions: ((request: any) -> boolean)?,
}

local function copy(value: any): any
	if type(value) ~= "table" then return value end
	local result = {}
	for key, child in value do result[copy(key)] = copy(child) end
	return result
end

local function canonical(value: any): string
	local valueType = type(value)
	if valueType == "nil" then return "n" end
	if valueType == "boolean" then return if value then "b1" else "b0" end
	if valueType == "number" then return "d" .. string.format("%.17g", value) end
	if valueType == "string" then return "s" .. tostring(#value) .. ":" .. value end
	local keys = {}
	for key in value do table.insert(keys, key) end
	table.sort(keys)
	local fragments = { "t{" }
	for _, key in keys do
		table.insert(fragments, canonical(key))
		table.insert(fragments, canonical(value[key]))
	end
	table.insert(fragments, "}")
	return table.concat(fragments)
end

local function fingerprint(request: any): string
	return canonical({
		transactionDefinitionId = request.transactionDefinitionId,
		intentDefinitionId = request.intentDefinitionId,
		actorUserId = request.actorUserId,
		payload = request.payload,
	})
end

function TransactionBoundary.new(options: any?)
	local self = setmetatable({}, TransactionBoundary)
	self._records = {}
	self._outcomes = {}
	self._onResult = options and options.onResult or nil
	self._onRecord = options and options.onRecord or nil
	self._clock = options and options.clock or os.time
	return self
end

function TransactionBoundary:_writeRecord(record: any)
	local validation = TransactionValidator.validateRecord(record)
	if not validation.ok then return validation end
	self._records[record.operationId] = copy(record)
	if self._onRecord then
		local ok = pcall(self._onRecord, copy(record))
		if not ok then return Result.err(ErrorCodes.PERSISTENCE_UNAVAILABLE, "error.transaction.record_sink") end
	end
	return Result.ok(record)
end

function TransactionBoundary:_complete(request: any, requestFingerprint: string, outcome: any, status: string)
	local record = self._records[request.operationId]
	record.status = status
	record.completedAt = math.max(record.startedAt, self._clock())
	record.resultCode = if outcome.ok then nil else outcome.code
	local written = self:_writeRecord(record)
	if not written.ok then outcome = written end
	self._outcomes[request.operationId] = copy(outcome)
	if self._onResult then
		pcall(self._onResult, {
			operationId = request.operationId,
			transactionDefinitionId = request.transactionDefinitionId,
			actorUserId = request.actorUserId,
			ok = outcome.ok,
			code = if outcome.ok then nil else outcome.code,
			requestFingerprint = requestFingerprint,
		})
	end
	return outcome
end

function TransactionBoundary:execute(request: any, policy: Policy?, handler: (any) -> any)
	local validation = TransactionValidator.validateRequest(request)
	if not validation.ok then return validation end
	local requestFingerprint = fingerprint(request)
	local existing = self._records[request.operationId]
	if existing then
		if existing.requestFingerprint ~= requestFingerprint then
			return Result.err(ErrorCodes.CONFLICT, "error.transaction.operation_reused")
		end
		if existing.status == TransactionTypes.Statuses.Pending then
			return Result.err(ErrorCodes.CONFLICT, "error.transaction.in_progress")
		end
		local replay = copy(self._outcomes[request.operationId])
		replay.replayed = true
		return replay
	end

	local startedAt = math.max(request.createdAt, self._clock())
	local pending = {
		schemaVersion = TransactionTypes.CURRENT_SCHEMA_VERSION,
		operationId = request.operationId,
		transactionDefinitionId = request.transactionDefinitionId,
		intentDefinitionId = request.intentDefinitionId,
		actorUserId = request.actorUserId,
		status = TransactionTypes.Statuses.Pending,
		requestFingerprint = requestFingerprint,
		startedAt = startedAt,
		completedAt = nil,
		resultCode = nil,
		relatedVehicleId = request.payload.vehicleId,
		relatedPartId = request.payload.partId,
		currencyDefinitionId = nil,
		delta = nil,
		balanceBefore = nil,
		balanceAfter = nil,
	}
	local pendingWrite = self:_writeRecord(pending)
	if not pendingWrite.ok then return pendingWrite end

	if policy and policy.authorize then
		local ok, authorized = pcall(policy.authorize, request)
		if not ok then return self:_complete(request, requestFingerprint, Result.err(ErrorCodes.INTERNAL_FAILURE, "error.internal"), TransactionTypes.Statuses.Failed) end
		if not authorized then return self:_complete(request, requestFingerprint, Result.err(ErrorCodes.UNAUTHORIZED, "error.transaction.unauthorized"), TransactionTypes.Statuses.Rejected) end
	end
	if policy and policy.validatePreconditions then
		local ok, validState = pcall(policy.validatePreconditions, request)
		if not ok then return self:_complete(request, requestFingerprint, Result.err(ErrorCodes.INTERNAL_FAILURE, "error.internal"), TransactionTypes.Statuses.Failed) end
		if not validState then return self:_complete(request, requestFingerprint, Result.err(ErrorCodes.INVALID_STATE, "error.transaction.precondition"), TransactionTypes.Statuses.Rejected) end
	end

	local ok, outcome = pcall(handler, request)
	if not ok or type(outcome) ~= "table" or type(outcome.ok) ~= "boolean" then
		outcome = Result.err(ErrorCodes.INTERNAL_FAILURE, "error.internal")
	end
	local status = if outcome.ok then TransactionTypes.Statuses.Committed
		elseif outcome.code == ErrorCodes.INTERNAL_FAILURE or outcome.code == ErrorCodes.PERSISTENCE_UNAVAILABLE then TransactionTypes.Statuses.Failed
		else TransactionTypes.Statuses.Rejected
	return self:_complete(request, requestFingerprint, outcome, status)
end

function TransactionBoundary:getRecord(operationId: string)
	local record = self._records[operationId]
	if record == nil then return Result.err(ErrorCodes.NOT_FOUND, "error.transaction.not_found") end
	return Result.ok(copy(record))
end

return TransactionBoundary
