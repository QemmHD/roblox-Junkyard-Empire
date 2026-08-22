--!strict

local CustodyJournalTypes = require(script.Parent.Parent.Types.CustodyJournalTypes)
local CustodyRecoveryTypes = require(script.Parent.Parent.Types.CustodyRecoveryTypes)
local ErrorCodes = require(script.Parent.Parent.Util.ErrorCodes)
local Id = require(script.Parent.Parent.Util.Id)
local Result = require(script.Parent.Parent.Util.Result)
local CustodyWriteSetValidator = require(script.Parent.CustodyWriteSetValidator)

local CustodyRecoveryOutcomeValidator = {}

local OUTCOME_KEYS = {
	schemaVersion = true,
	operationId = true,
	status = true,
	writeSet = true,
	ledgerReplayed = true,
	journalReplayed = true,
}

local function hasOnlyKeys(value: any): boolean
	if type(value) ~= "table" then return false end
	for key in value do
		if type(key) ~= "string" or not OUTCOME_KEYS[key] then return false end
	end
	return true
end

function CustodyRecoveryOutcomeValidator.validate(outcome: any)
	if not hasOnlyKeys(outcome)
		or outcome.schemaVersion ~= CustodyRecoveryTypes.CURRENT_SCHEMA_VERSION
		or not Id.isOperationId(outcome.operationId)
		or outcome.status ~= CustodyJournalTypes.Statuses.Committed
		or type(outcome.ledgerReplayed) ~= "boolean"
		or type(outcome.journalReplayed) ~= "boolean" then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.custody_recovery.outcome")
	end
	local writeSetValidation = CustodyWriteSetValidator.validate(outcome.writeSet)
	if not writeSetValidation.ok then return writeSetValidation end
	if outcome.writeSet.operationId ~= outcome.operationId then
		return Result.err(ErrorCodes.CONFLICT, "error.custody_recovery.outcome_link")
	end
	return Result.ok(outcome)
end

return table.freeze(CustodyRecoveryOutcomeValidator)
