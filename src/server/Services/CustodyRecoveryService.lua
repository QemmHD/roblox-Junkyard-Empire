--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local CustodyJournalTypes = require(Shared.Types.CustodyJournalTypes)
local DeepFreeze = require(Shared.Util.DeepFreeze)
local ErrorCodes = require(Shared.Util.ErrorCodes)
local Id = require(Shared.Util.Id)
local Result = require(Shared.Util.Result)
local CustodyJournalValidator = require(Shared.Validation.CustodyJournalValidator)

local CustodyRecoveryService = {}
CustodyRecoveryService.__index = CustodyRecoveryService

function CustodyRecoveryService.new(options: any)
	assert(type(options) == "table" and type(options.custodyJournal) == "table", "custodyJournal required")
	assert(type(options.provenanceLedger) == "table", "provenanceLedger required")
	assert(type(options.custodyJournal.get) == "function"
		and type(options.custodyJournal.markCommitted) == "function"
		and type(options.custodyJournal.listPending) == "function", "valid custodyJournal required")
	assert(type(options.provenanceLedger.applyCustodyWriteSet) == "function", "valid provenanceLedger required")
	local self = setmetatable({}, CustodyRecoveryService)
	self._journal = options.custodyJournal
	self._ledger = options.provenanceLedger
	return self
end

function CustodyRecoveryService:recover(operationId: string)
	if not Id.isOperationId(operationId) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.custody_recovery.operation")
	end
	local entry = self._journal:get(operationId)
	if not entry.ok then return entry end
	local validation = CustodyJournalValidator.validate(entry.value)
	if not validation.ok then return validation end
	local applied = self._ledger:applyCustodyWriteSet(entry.value.writeSet)
	if not applied.ok then return applied end
	local committed = self._journal:markCommitted(operationId, entry.value.writeSet)
	if not committed.ok then return committed end
	local outcome = Result.ok(DeepFreeze.copy({
		operationId = operationId,
		status = CustodyJournalTypes.Statuses.Committed,
		writeSet = applied.value,
		ledgerReplayed = applied.replayed == true,
		journalReplayed = committed.replayed == true,
	}))
	if entry.value.status == CustodyJournalTypes.Statuses.Committed and applied.replayed then outcome.replayed = true end
	return outcome
end

function CustodyRecoveryService:recoverPending()
	local pending = self._journal:listPending()
	if not pending.ok then return pending end
	local outcomes = {}
	local recoveredCount = 0
	local failureCount = 0
	for _, entry in pending.value do
		local recovered = self:recover(entry.operationId)
		if recovered.ok then
			recoveredCount += 1
			table.insert(outcomes, {
				operationId = entry.operationId,
				ok = true,
				value = recovered.value,
			})
		else
			failureCount += 1
			table.insert(outcomes, {
				operationId = entry.operationId,
				ok = false,
				code = recovered.code,
				messageKey = recovered.messageKey,
			})
		end
	end
	return Result.ok(DeepFreeze.copy({
		attemptedCount = #pending.value,
		recoveredCount = recoveredCount,
		failureCount = failureCount,
		outcomes = outcomes,
	}))
end

return CustodyRecoveryService
