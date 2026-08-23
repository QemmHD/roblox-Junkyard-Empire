--!strict

local CustodyRecoveryPlannerConfig = require(script.Parent.Parent.Config.CustodyRecoveryPlannerConfig)
local CustodyRecoveryPlannerTypes = require(script.Parent.Parent.Types.CustodyRecoveryPlannerTypes)
local ErrorCodes = require(script.Parent.Parent.Util.ErrorCodes)
local Id = require(script.Parent.Parent.Util.Id)
local Result = require(script.Parent.Parent.Util.Result)
local ValueValidator = require(script.Parent.ValueValidator)

local CustodyRecoveryPlannerValidator = {}

local REPORT_KEYS = {
	schemaVersion = true,
	runId = true,
	leaseEpoch = true,
	startedAt = true,
	completedAt = true,
	clockDegraded = true,
	cancelled = true,
	operationBudget = true,
	cursorBeforeOperationId = true,
	cursorAfterOperationId = true,
	listedCount = true,
	consideredCount = true,
	attemptedCount = true,
	recoveredCount = true,
	replayedCount = true,
	deferredCount = true,
	quarantinedCount = true,
	skippedQuarantinedCount = true,
	remainingCount = true,
	entries = true,
}

local ENTRY_KEYS = {
	operationId = true,
	status = true,
	attempted = true,
	attemptCount = true,
	code = true,
	messageKey = true,
}

local QUARANTINE_KEYS = {
	schemaVersion = true,
	operationId = true,
	attemptCount = true,
	code = true,
	messageKey = true,
	quarantinedAt = true,
}

local function hasOnlyKeys(value: any, allowed: {[string]: boolean}): boolean
	if type(value) ~= "table" then return false end
	for key in value do
		if type(key) ~= "string" or not allowed[key] then return false end
	end
	return true
end

local function validMessageKey(value: any): boolean
	return type(value) == "string" and #value >= 1 and #value <= 128
end

function CustodyRecoveryPlannerValidator.validateQuarantineRecord(record: any)
	if not hasOnlyKeys(record, QUARANTINE_KEYS)
		or record.schemaVersion ~= CustodyRecoveryPlannerTypes.QUARANTINE_SCHEMA_VERSION
		or not Id.isOperationId(record.operationId)
		or not ValueValidator.isNonNegativeInteger(record.attemptCount) or record.attemptCount < 1
		or not ErrorCodes.isKnown(record.code)
		or not validMessageKey(record.messageKey)
		or not ValueValidator.isNonNegativeInteger(record.quarantinedAt) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.custody_recovery_planner.quarantine")
	end
	return Result.ok(record)
end

function CustodyRecoveryPlannerValidator.validateReport(report: any)
	if not hasOnlyKeys(report, REPORT_KEYS)
		or report.schemaVersion ~= CustodyRecoveryPlannerTypes.CURRENT_SCHEMA_VERSION
		or not Id.isOperationId(report.runId)
		or not ValueValidator.isNonNegativeInteger(report.leaseEpoch) or report.leaseEpoch < 1
		or not ValueValidator.isNonNegativeInteger(report.startedAt)
		or not ValueValidator.isNonNegativeInteger(report.completedAt)
		or report.completedAt < report.startedAt
		or type(report.clockDegraded) ~= "boolean"
		or type(report.cancelled) ~= "boolean"
		or not ValueValidator.isNonNegativeInteger(report.operationBudget)
		or report.operationBudget < 1
		or report.operationBudget > CustodyRecoveryPlannerConfig.MaxOperationsPerRun
		or (report.cursorBeforeOperationId ~= nil and not Id.isOperationId(report.cursorBeforeOperationId))
		or (report.cursorAfterOperationId ~= nil and not Id.isOperationId(report.cursorAfterOperationId))
		or not ValueValidator.isArray(report.entries) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.custody_recovery_planner.report")
	end
	for _, count in {
		report.listedCount,
		report.consideredCount,
		report.attemptedCount,
		report.recoveredCount,
		report.replayedCount,
		report.deferredCount,
		report.quarantinedCount,
		report.skippedQuarantinedCount,
		report.remainingCount,
	} do
		if not ValueValidator.isNonNegativeInteger(count) then
			return Result.err(ErrorCodes.VALIDATION_FAILED, "error.custody_recovery_planner.count")
		end
	end
	local expectedConsidered = math.min(report.listedCount, report.operationBudget)
	if report.listedCount > CustodyRecoveryPlannerConfig.MaxQuarantineEntries
		or report.consideredCount > expectedConsidered
		or (not report.cancelled and report.consideredCount ~= expectedConsidered)
		or report.consideredCount ~= #report.entries
		or report.remainingCount ~= report.listedCount - report.consideredCount
		or (report.listedCount == 0 and report.cursorAfterOperationId ~= nil)
		or (report.listedCount > 0 and report.cursorAfterOperationId == nil) then
		return Result.err(ErrorCodes.INVALID_STATE, "error.custody_recovery_planner.bounds")
	end

	local attemptedCount = 0
	local recoveredCount = 0
	local replayedCount = 0
	local deferredCount = 0
	local quarantinedCount = 0
	local skippedQuarantinedCount = 0
	local previousOperationId = nil
	for _, entry in report.entries do
		if not hasOnlyKeys(entry, ENTRY_KEYS)
			or not Id.isOperationId(entry.operationId)
			or not CustodyRecoveryPlannerTypes.isStatus(entry.status)
			or type(entry.attempted) ~= "boolean"
			or not ValueValidator.isNonNegativeInteger(entry.attemptCount) or entry.attemptCount < 1
			or (previousOperationId ~= nil and entry.operationId <= previousOperationId) then
			return Result.err(ErrorCodes.VALIDATION_FAILED, "error.custody_recovery_planner.entry")
		end
		previousOperationId = entry.operationId
		if entry.attempted then attemptedCount += 1 end
		if entry.status == CustodyRecoveryPlannerTypes.Statuses.Recovered
			or entry.status == CustodyRecoveryPlannerTypes.Statuses.Replayed then
			if not entry.attempted or entry.code ~= nil or entry.messageKey ~= nil then
				return Result.err(ErrorCodes.INVALID_STATE, "error.custody_recovery_planner.success_entry")
			end
			if entry.status == CustodyRecoveryPlannerTypes.Statuses.Recovered then recoveredCount += 1 else replayedCount += 1 end
		else
			if not ErrorCodes.isKnown(entry.code) or not validMessageKey(entry.messageKey) then
				return Result.err(ErrorCodes.INVALID_STATE, "error.custody_recovery_planner.failure_entry")
			end
			if entry.status == CustodyRecoveryPlannerTypes.Statuses.Deferred then
				if not entry.attempted then return Result.err(ErrorCodes.INVALID_STATE, "error.custody_recovery_planner.deferred_entry") end
				deferredCount += 1
			else
				quarantinedCount += 1
				if not entry.attempted then skippedQuarantinedCount += 1 end
			end
		end
	end
	if attemptedCount ~= report.attemptedCount
		or recoveredCount ~= report.recoveredCount
		or replayedCount ~= report.replayedCount
		or deferredCount ~= report.deferredCount
		or quarantinedCount ~= report.quarantinedCount
		or skippedQuarantinedCount ~= report.skippedQuarantinedCount then
		return Result.err(ErrorCodes.CONFLICT, "error.custody_recovery_planner.summary")
	end
	return Result.ok(report)
end

return table.freeze(CustodyRecoveryPlannerValidator)
