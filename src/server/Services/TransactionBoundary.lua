--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local TransactionTypes = require(Shared.Types.TransactionTypes)
local ErrorCodes = require(Shared.Util.ErrorCodes)
local Result = require(Shared.Util.Result)
local TransactionFingerprint = require(Shared.Util.TransactionFingerprint)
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
	local previous = self._records[record.operationId]
	self._records[record.operationId] = copy(record)
	if self._onRecord then
		local ok, accepted = pcall(self._onRecord, copy(record))
		if not ok or accepted == false or (type(accepted) == "table" and accepted.ok == false) then
			self._records[record.operationId] = previous
			return Result.err(ErrorCodes.PERSISTENCE_UNAVAILABLE, "error.transaction.record_sink")
		end
	end
	return Result.ok(record)
end

function TransactionBoundary:_complete(request: any, requestFingerprint: string, outcome: any, status: string)
	local record = copy(self._records[request.operationId])
	record.status = status
	local clockOk, clockValue = pcall(self._clock)
	if not clockOk or type(clockValue) ~= "number" or clockValue < 0 or clockValue % 1 ~= 0 then
		outcome = Result.err(ErrorCodes.RECOVERY_REQUIRED, "error.transaction.completion_clock")
		record.status = TransactionTypes.Statuses.Failed
		clockValue = record.startedAt
	end
	record.completedAt = math.max(record.startedAt, clockValue)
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

local function validateHydratedOutcome(record: any, outcome: any): boolean
	if record.status == TransactionTypes.Statuses.Pending then return outcome == nil end
	if type(outcome) ~= "table" or type(outcome.ok) ~= "boolean" then return false end
	if record.status == TransactionTypes.Statuses.Committed then return outcome.ok == true end
	return outcome.ok == false and outcome.code == record.resultCode
end

function TransactionBoundary:hydrate(record: any, outcome: any?)
	local preflight = self:validateHydration(record, outcome)
	if not preflight.ok then return preflight end
	if preflight.value.replayed then
		local replay = Result.ok(copy(self._records[record.operationId]))
		replay.replayed = true
		return replay
	end
	self._records[record.operationId] = copy(record)
	if outcome ~= nil then self._outcomes[record.operationId] = copy(outcome) end
	local hydrated = Result.ok(copy(record))
	hydrated.hydrated = true
	return hydrated
end

function TransactionBoundary:validateHydration(record: any, outcome: any?)
	local validation = TransactionValidator.validateRecord(record)
	if not validation.ok then return validation end
	if not validateHydratedOutcome(record, outcome) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.transaction.hydration_outcome")
	end
	local existing = self._records[record.operationId]
	if existing ~= nil then
		local existingOutcome = self._outcomes[record.operationId]
		if canonical(existing) ~= canonical(record) or canonical(existingOutcome) ~= canonical(outcome) then
			return Result.err(ErrorCodes.CONFLICT, "error.transaction.hydration_conflict")
		end
		return Result.ok({ replayed = true })
	end
	return Result.ok({ replayed = false })
end

function TransactionBoundary:validateReconciliationRequest(request: any)
	local validation = TransactionValidator.validateRequest(request)
	if not validation.ok then return validation end
	local existing = self._records[request.operationId]
	if existing == nil then return Result.err(ErrorCodes.NOT_FOUND, "error.transaction.not_found") end
	if existing.requestFingerprint ~= TransactionFingerprint.fromRequest(request) then
		return Result.err(ErrorCodes.CONFLICT, "error.transaction.operation_reused")
	end
	if existing.status ~= TransactionTypes.Statuses.Pending
		and existing.status ~= TransactionTypes.Statuses.Committed
		and not (existing.status == TransactionTypes.Statuses.Failed
			and (existing.resultCode == ErrorCodes.PERSISTENCE_UNAVAILABLE
				or existing.resultCode == ErrorCodes.RECOVERY_REQUIRED)) then
		return Result.err(ErrorCodes.INVALID_STATE, "error.transaction.reconciliation_state")
	end
	return Result.ok(copy(existing))
end

function TransactionBoundary:reconcileCommitted(request: any, outcome: any, policy: any)
	if type(outcome) ~= "table" or outcome.ok ~= true
		or type(policy) ~= "table" or type(policy.validateEvidence) ~= "function" then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.transaction.reconciliation_input")
	end
	local reconciliationRequest = self:validateReconciliationRequest(request)
	if not reconciliationRequest.ok then return reconciliationRequest end
	local requestFingerprint = TransactionFingerprint.fromRequest(request)
	local existing = reconciliationRequest.value
	local evidenceOk, evidenceAccepted = pcall(policy.validateEvidence, request, outcome)
	if not evidenceOk then return Result.err(ErrorCodes.INTERNAL_FAILURE, "error.transaction.reconciliation_evidence") end
	if evidenceAccepted ~= true then return Result.err(ErrorCodes.UNAUTHORIZED, "error.transaction.reconciliation_rejected") end
	if existing.status == TransactionTypes.Statuses.Committed then
		local previousOutcome = self._outcomes[request.operationId]
		if canonical(previousOutcome) ~= canonical(outcome) then
			return Result.err(ErrorCodes.CONFLICT, "error.transaction.reconciliation_outcome")
		end
		local replay = copy(outcome)
		replay.replayed = true
		return replay
	end
	local clockOk, clockValue = pcall(self._clock)
	if not clockOk or type(clockValue) ~= "number" or clockValue < 0 or clockValue % 1 ~= 0 then
		return Result.err(ErrorCodes.INTERNAL_FAILURE, "error.transaction.clock")
	end
	local committedRecord = copy(existing)
	committedRecord.status = TransactionTypes.Statuses.Committed
	committedRecord.completedAt = math.max(existing.startedAt, clockValue)
	committedRecord.resultCode = nil
	local written = self:_writeRecord(committedRecord)
	if not written.ok then return written end
	self._outcomes[request.operationId] = copy(outcome)
	if self._onResult then
		pcall(self._onResult, {
			operationId = request.operationId,
			transactionDefinitionId = request.transactionDefinitionId,
			actorUserId = request.actorUserId,
			ok = true,
			code = nil,
			requestFingerprint = requestFingerprint,
			reconciled = true,
		})
	end
	local reconciled = copy(outcome)
	reconciled.reconciled = true
	return reconciled
end

function TransactionBoundary:execute(request: any, policy: Policy?, handler: (any) -> any)
	local validation = TransactionValidator.validateRequest(request)
	if not validation.ok then return validation end
	local requestFingerprint = TransactionFingerprint.fromRequest(request)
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

	local clockOk, clockValue = pcall(self._clock)
	if not clockOk or type(clockValue) ~= "number" or clockValue < 0 or clockValue % 1 ~= 0 then
		return Result.err(ErrorCodes.INTERNAL_FAILURE, "error.transaction.clock")
	end
	local startedAt = math.max(request.createdAt, clockValue)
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
