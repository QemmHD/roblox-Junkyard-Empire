--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local CustodyRecoveryPlannerConfig = require(Shared.Config.CustodyRecoveryPlannerConfig)
local CustodyRecoveryPlannerTypes = require(Shared.Types.CustodyRecoveryPlannerTypes)
local DeepFreeze = require(Shared.Util.DeepFreeze)
local ErrorCodes = require(Shared.Util.ErrorCodes)
local Id = require(Shared.Util.Id)
local Result = require(Shared.Util.Result)
local ValueValidator = require(Shared.Validation.ValueValidator)
local CustodyRecoveryLeaseValidator = require(Shared.Validation.CustodyRecoveryLeaseValidator)
local CustodyRecoveryPlannerValidator = require(Shared.Validation.CustodyRecoveryPlannerValidator)
local MemoryCustodyRecoveryLeaseStore = require(script.Parent.Parent.Adapters.MemoryCustodyRecoveryLeaseStore)
local IdService = require(script.Parent.IdService)

local CustodyStartupRecoveryPlanner = {}
CustodyStartupRecoveryPlanner.__index = CustodyStartupRecoveryPlanner

local function copy(value: any): any
	if type(value) ~= "table" then return value end
	local result = {}
	for key, child in value do result[copy(key)] = copy(child) end
	return result
end

local function protected(value: any)
	return Result.ok(DeepFreeze.copy(value))
end

local function validBound(value: any, maximum: number): boolean
	return ValueValidator.isNonNegativeInteger(value) and value >= 1 and value <= maximum
end

local function normalizedFailure(outcome: any): any
	if type(outcome) == "table" and outcome.ok == false
		and type(outcome.code) == "string" and ErrorCodes.isKnown(outcome.code)
		and type(outcome.messageKey) == "string" and #outcome.messageKey >= 1 and #outcome.messageKey <= 128 then
		return Result.err(outcome.code, outcome.messageKey)
	end
	return Result.err(ErrorCodes.INTERNAL_FAILURE, "error.custody_recovery_planner.executor")
end

local function validLeaseStore(value: any): boolean
	if type(value) ~= "table" then return false end
	for _, methodName in {
		"acquire",
		"getActiveLease",
		"requestCancellation",
		"isCancellationRequested",
		"checkpoint",
		"getCursor",
		"release",
	} do
		if type(value[methodName]) ~= "function" then return false end
	end
	return true
end

local function cursorStartIndex(operationIds: {string}, nextOperationId: string?): number
	if #operationIds == 0 or nextOperationId == nil then return 1 end
	for index, operationId in operationIds do
		if operationId >= nextOperationId then return index end
	end
	return 1
end

function CustodyStartupRecoveryPlanner.new(options: any)
	assert(type(options) == "table", "options required")
	assert(type(options.snapshotRepository) == "table"
		and type(options.snapshotRepository.listOperationIds) == "function", "enumerable snapshotRepository required")
	assert(type(options.hydrationService) == "table"
		and type(options.hydrationService.hydrateAndReconcile) == "function", "hydrationService required")
	local maxOperations = options.maxOperationsPerRun or CustodyRecoveryPlannerConfig.MaxOperationsPerRun
	local maxAttempts = options.maxAttemptsPerOperation or CustodyRecoveryPlannerConfig.MaxAttemptsPerOperation
	local maxReports = options.maxReports or CustodyRecoveryPlannerConfig.MaxReports
	assert(validBound(maxOperations, CustodyRecoveryPlannerConfig.MaxOperationsPerRun), "valid maxOperationsPerRun required")
	assert(validBound(maxAttempts, CustodyRecoveryPlannerConfig.MaxAttemptsPerOperation), "valid maxAttemptsPerOperation required")
	assert(validBound(maxReports, CustodyRecoveryPlannerConfig.MaxReports), "valid maxReports required")
	local leaseStore = options.leaseStore or MemoryCustodyRecoveryLeaseStore.new()
	assert(validLeaseStore(leaseStore), "valid leaseStore required")
	local self = setmetatable({}, CustodyStartupRecoveryPlanner)
	self._repository = options.snapshotRepository
	self._hydrationService = options.hydrationService
	self._leaseStore = leaseStore
	self._clock = options.clock or os.time
	self._runIdFactory = options.runIdFactory or IdService.newOperationId
	self._maxOperationsPerRun = maxOperations
	self._maxAttemptsPerOperation = maxAttempts
	self._maxReports = maxReports
	self._attempts = {}
	self._quarantine = {}
	self._quarantineCount = 0
	self._reports = {}
	self._reportCount = 0
	return self
end

function CustodyStartupRecoveryPlanner:_storeCall(methodName: string, arguments: any)
	local method = self._leaseStore[methodName]
	local argumentCount = arguments.n or #arguments
	local callOk, outcome = pcall(method, self._leaseStore, table.unpack(arguments, 1, argumentCount))
	if not callOk or type(outcome) ~= "table" or type(outcome.ok) ~= "boolean" then
		return Result.err(ErrorCodes.INTERNAL_FAILURE, "error.custody_recovery_lease.store")
	end
	if not outcome.ok then return normalizedFailure(outcome) end
	return outcome
end

function CustodyStartupRecoveryPlanner:_operationIds()
	local listedOk, listed = pcall(function() return self._repository:listOperationIds() end)
	if not listedOk then return Result.err(ErrorCodes.INTERNAL_FAILURE, "error.custody_recovery_planner.enumeration") end
	if type(listed) ~= "table" or listed.ok ~= true or not ValueValidator.isArray(listed.value)
		or #listed.value > CustodyRecoveryPlannerConfig.MaxQuarantineEntries then
		return if type(listed) == "table" and listed.ok == false
			then normalizedFailure(listed)
			else Result.err(ErrorCodes.VALIDATION_FAILED, "error.custody_recovery_planner.enumeration")
	end
	local operationIds = {}
	local seen = {}
	for _, operationId in listed.value do
		if not Id.isOperationId(operationId) or seen[operationId] then
			return Result.err(ErrorCodes.VALIDATION_FAILED, "error.custody_recovery_planner.operation_index")
		end
		seen[operationId] = true
		table.insert(operationIds, operationId)
	end
	table.sort(operationIds)
	return Result.ok(operationIds)
end

function CustodyStartupRecoveryPlanner:_quarantineOperation(operationId: string, attemptCount: number, failure: any, timestamp: number)
	local existing = self._quarantine[operationId]
	if existing ~= nil then return Result.ok(existing) end
	if self._quarantineCount >= CustodyRecoveryPlannerConfig.MaxQuarantineEntries then
		return Result.err(ErrorCodes.INVALID_STATE, "error.custody_recovery_planner.quarantine_capacity")
	end
	local record = {
		schemaVersion = CustodyRecoveryPlannerTypes.QUARANTINE_SCHEMA_VERSION,
		operationId = operationId,
		attemptCount = attemptCount,
		code = failure.code,
		messageKey = failure.messageKey,
		quarantinedAt = timestamp,
	}
	local validation = CustodyRecoveryPlannerValidator.validateQuarantineRecord(record)
	if not validation.ok then return validation end
	self._quarantine[operationId] = copy(record)
	self._quarantineCount += 1
	return Result.ok(record)
end

function CustodyStartupRecoveryPlanner:_checkpoint(lease: any, nextOperationId: string?, lastCompletedOperationId: string?)
	local outcome = self:_storeCall("checkpoint", table.pack(
		lease.runId,
		lease.epoch,
		nextOperationId,
		lastCompletedOperationId,
		lease.acquiredAt
	))
	if not outcome.ok then return outcome end
	local validation = CustodyRecoveryLeaseValidator.validateCursor(outcome.value)
	if not validation.ok then return validation end
	if outcome.value.epoch ~= lease.epoch then
		return Result.err(ErrorCodes.CONFLICT, "error.custody_recovery_lease.cursor_epoch")
	end
	return outcome
end

function CustodyStartupRecoveryPlanner:_runWithLease(lease: any)
	local cursorOutcome = self:_storeCall("getCursor", {})
	if not cursorOutcome.ok then return cursorOutcome end
	local cursorValidation = CustodyRecoveryLeaseValidator.validateCursor(cursorOutcome.value)
	if not cursorValidation.ok then return cursorValidation end
	local cursorBeforeOperationId = cursorOutcome.value.nextOperationId
	local lastCompletedOperationId = cursorOutcome.value.lastCompletedOperationId

	local listed = self:_operationIds()
	if not listed.ok then return listed end
	local statuses = CustodyRecoveryPlannerTypes.Statuses
	local operationBudget = self._maxOperationsPerRun
	local selectedCount = math.min(#listed.value, operationBudget)
	local selectedOperationIds = {}
	local nextWindowOperationId = nil
	if selectedCount > 0 then
		local startIndex = cursorStartIndex(listed.value, cursorBeforeOperationId)
		for offset = 0, selectedCount - 1 do
			local index = ((startIndex - 1 + offset) % #listed.value) + 1
			table.insert(selectedOperationIds, listed.value[index])
		end
		local nextWindowIndex = ((startIndex - 1 + selectedCount) % #listed.value) + 1
		nextWindowOperationId = listed.value[nextWindowIndex]
	end

	local initialCheckpoint = self:_checkpoint(lease, selectedOperationIds[1], lastCompletedOperationId)
	if not initialCheckpoint.ok then return initialCheckpoint end

	local entries = {}
	local attemptedCount = 0
	local recoveredCount = 0
	local replayedCount = 0
	local deferredCount = 0
	local quarantinedCount = 0
	local skippedQuarantinedCount = 0
	local cancelled = false
	for index, operationId in selectedOperationIds do
		local cancellation = self:_storeCall("isCancellationRequested", { lease.runId, lease.epoch })
		if not cancellation.ok then return cancellation end
		if type(cancellation.value) ~= "boolean" then
			return Result.err(ErrorCodes.INTERNAL_FAILURE, "error.custody_recovery_lease.cancellation_state")
		end
		if cancellation.value then
			cancelled = true
			break
		end

		local quarantined = self._quarantine[operationId]
		if quarantined ~= nil then
			table.insert(entries, {
				operationId = operationId,
				status = statuses.Quarantined,
				attempted = false,
				attemptCount = quarantined.attemptCount,
				code = quarantined.code,
				messageKey = quarantined.messageKey,
			})
			quarantinedCount += 1
			skippedQuarantinedCount += 1
		else
			local attemptCount = (self._attempts[operationId] or 0) + 1
			self._attempts[operationId] = attemptCount
			attemptedCount += 1
			local executionOk, outcome = pcall(function()
				return self._hydrationService:hydrateAndReconcile(operationId)
			end)
			if executionOk and type(outcome) == "table" and outcome.ok == true then
				local status = if outcome.replayed then statuses.Replayed else statuses.Recovered
				table.insert(entries, {
					operationId = operationId,
					status = status,
					attempted = true,
					attemptCount = attemptCount,
					code = nil,
					messageKey = nil,
				})
				if status == statuses.Replayed then replayedCount += 1 else recoveredCount += 1 end
				self._attempts[operationId] = nil
			else
				local failure = normalizedFailure(if executionOk then outcome else nil)
				local retryable = CustodyRecoveryPlannerConfig.RetryableCodes[failure.code] == true
				if retryable and attemptCount < self._maxAttemptsPerOperation then
					table.insert(entries, {
						operationId = operationId,
						status = statuses.Deferred,
						attempted = true,
						attemptCount = attemptCount,
						code = failure.code,
						messageKey = failure.messageKey,
					})
					deferredCount += 1
				else
					local stored = self:_quarantineOperation(operationId, attemptCount, failure, lease.acquiredAt)
					if not stored.ok then return stored end
					table.insert(entries, {
						operationId = operationId,
						status = statuses.Quarantined,
						attempted = true,
						attemptCount = attemptCount,
						code = failure.code,
						messageKey = failure.messageKey,
					})
					quarantinedCount += 1
				end
			end
		end

		lastCompletedOperationId = operationId
		local nextOperationId = selectedOperationIds[index + 1] or nextWindowOperationId
		local checkpoint = self:_checkpoint(lease, nextOperationId, lastCompletedOperationId)
		if not checkpoint.ok then return checkpoint end
	end

	table.sort(entries, function(first, second) return first.operationId < second.operationId end)
	local cursorAfter = self:_storeCall("getCursor", {})
	if not cursorAfter.ok then return cursorAfter end
	local cursorAfterValidation = CustodyRecoveryLeaseValidator.validateCursor(cursorAfter.value)
	if not cursorAfterValidation.ok then return cursorAfterValidation end
	if cursorAfter.value.epoch ~= lease.epoch then
		return Result.err(ErrorCodes.CONFLICT, "error.custody_recovery_lease.cursor_epoch")
	end

	local completedClockOk, completedAt = pcall(self._clock)
	local clockDegraded = not completedClockOk or not ValueValidator.isNonNegativeInteger(completedAt)
	if clockDegraded then completedAt = lease.acquiredAt else completedAt = math.max(lease.acquiredAt, completedAt) end
	local report = {
		schemaVersion = CustodyRecoveryPlannerTypes.CURRENT_SCHEMA_VERSION,
		runId = lease.runId,
		leaseEpoch = lease.epoch,
		startedAt = lease.acquiredAt,
		completedAt = completedAt,
		clockDegraded = clockDegraded,
		cancelled = cancelled,
		operationBudget = operationBudget,
		cursorBeforeOperationId = cursorBeforeOperationId,
		cursorAfterOperationId = cursorAfter.value.nextOperationId,
		listedCount = #listed.value,
		consideredCount = #entries,
		attemptedCount = attemptedCount,
		recoveredCount = recoveredCount,
		replayedCount = replayedCount,
		deferredCount = deferredCount,
		quarantinedCount = quarantinedCount,
		skippedQuarantinedCount = skippedQuarantinedCount,
		remainingCount = #listed.value - #entries,
		entries = entries,
	}
	local validation = CustodyRecoveryPlannerValidator.validateReport(report)
	if not validation.ok then return validation end
	return Result.ok(report)
end

function CustodyStartupRecoveryPlanner:run()
	if self._reportCount >= self._maxReports then
		return Result.err(ErrorCodes.INVALID_STATE, "error.custody_recovery_planner.report_capacity")
	end
	local runIdOk, runId = pcall(self._runIdFactory)
	if not runIdOk or not Id.isOperationId(runId) then
		return Result.err(ErrorCodes.INTERNAL_FAILURE, "error.custody_recovery_planner.run_id")
	end
	if self._reports[runId] ~= nil then
		return Result.err(ErrorCodes.CONFLICT, "error.custody_recovery_planner.run_reused")
	end
	local clockOk, startedAt = pcall(self._clock)
	if not clockOk or not ValueValidator.isNonNegativeInteger(startedAt) then
		return Result.err(ErrorCodes.INTERNAL_FAILURE, "error.custody_recovery_planner.clock")
	end
	local acquired = self:_storeCall("acquire", { runId, startedAt })
	if not acquired.ok then return acquired end
	local leaseValidation = CustodyRecoveryLeaseValidator.validateLease(acquired.value)
	if not leaseValidation.ok then
		if type(acquired.value) == "table"
			and Id.isOperationId(acquired.value.runId)
			and ValueValidator.isNonNegativeInteger(acquired.value.epoch)
			and acquired.value.epoch >= 1 then
			local released = self:_storeCall("release", { acquired.value.runId, acquired.value.epoch })
			if not released.ok then return released end
		end
		return leaseValidation
	end
	if acquired.value.runId ~= runId then
		local released = self:_storeCall("release", { acquired.value.runId, acquired.value.epoch })
		if not released.ok then return released end
		return Result.err(ErrorCodes.CONFLICT, "error.custody_recovery_lease.run_link")
	end

	local executionOk, executionOutcome = pcall(function()
		return self:_runWithLease(acquired.value)
	end)
	local released = self:_storeCall("release", { acquired.value.runId, acquired.value.epoch })
	if not released.ok then return released end
	if not executionOk or type(executionOutcome) ~= "table" or type(executionOutcome.ok) ~= "boolean" then
		return Result.err(ErrorCodes.INTERNAL_FAILURE, "error.custody_recovery_planner.execution")
	end
	if not executionOutcome.ok then return normalizedFailure(executionOutcome) end

	local report = executionOutcome.value
	local validation = CustodyRecoveryPlannerValidator.validateReport(report)
	if not validation.ok then return validation end
	self._reports[runId] = copy(report)
	self._reportCount += 1
	return protected(report)
end

function CustodyStartupRecoveryPlanner:getActiveLease()
	local outcome = self:_storeCall("getActiveLease", {})
	if not outcome.ok then return outcome end
	local validation = CustodyRecoveryLeaseValidator.validateLease(outcome.value)
	if not validation.ok then return validation end
	return outcome
end

function CustodyStartupRecoveryPlanner:requestCancellation(runId: string, epoch: number)
	if not Id.isOperationId(runId)
		or not ValueValidator.isNonNegativeInteger(epoch)
		or epoch < 1 then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.custody_recovery_lease.token")
	end
	local clockOk, timestamp = pcall(self._clock)
	if not clockOk or not ValueValidator.isNonNegativeInteger(timestamp) then
		return Result.err(ErrorCodes.INTERNAL_FAILURE, "error.custody_recovery_lease.clock")
	end
	local outcome = self:_storeCall("requestCancellation", { runId, epoch, timestamp })
	if not outcome.ok then return outcome end
	local validation = CustodyRecoveryLeaseValidator.validateLease(outcome.value)
	if not validation.ok then return validation end
	return outcome
end

function CustodyStartupRecoveryPlanner:getCursor()
	local outcome = self:_storeCall("getCursor", {})
	if not outcome.ok then return outcome end
	local validation = CustodyRecoveryLeaseValidator.validateCursor(outcome.value)
	if not validation.ok then return validation end
	return outcome
end

function CustodyStartupRecoveryPlanner:getReport(runId: string)
	if not Id.isOperationId(runId) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.custody_recovery_planner.run_id")
	end
	local report = self._reports[runId]
	if report == nil then return Result.err(ErrorCodes.NOT_FOUND, "error.custody_recovery_planner.report_missing") end
	local validation = CustodyRecoveryPlannerValidator.validateReport(report)
	if not validation.ok then return validation end
	return protected(report)
end

function CustodyStartupRecoveryPlanner:listQuarantine()
	local records = {}
	for _, record in self._quarantine do
		local validation = CustodyRecoveryPlannerValidator.validateQuarantineRecord(record)
		if not validation.ok then return validation end
		table.insert(records, copy(record))
	end
	table.sort(records, function(first, second) return first.operationId < second.operationId end)
	return protected(records)
end

return CustodyStartupRecoveryPlanner
