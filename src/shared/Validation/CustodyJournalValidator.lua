--!strict

local CustodyJournalTypes = require(script.Parent.Parent.Types.CustodyJournalTypes)
local ErrorCodes = require(script.Parent.Parent.Util.ErrorCodes)
local Id = require(script.Parent.Parent.Util.Id)
local Result = require(script.Parent.Parent.Util.Result)
local ValueValidator = require(script.Parent.ValueValidator)
local CustodyWriteSetValidator = require(script.Parent.CustodyWriteSetValidator)

local CustodyJournalValidator = {}

local ENTRY_KEYS = {
	schemaVersion = true,
	operationId = true,
	status = true,
	writeSet = true,
	stagedAt = true,
	committedAt = true,
}

local function hasOnlyKeys(value: any): boolean
	if type(value) ~= "table" then return false end
	for key in value do
		if type(key) ~= "string" or not ENTRY_KEYS[key] then return false end
	end
	return true
end

function CustodyJournalValidator.validate(entry: any)
	if not hasOnlyKeys(entry)
		or entry.schemaVersion ~= CustodyJournalTypes.CURRENT_SCHEMA_VERSION
		or not Id.isOperationId(entry.operationId)
		or not CustodyJournalTypes.isStatus(entry.status)
		or not ValueValidator.isNonNegativeInteger(entry.stagedAt)
		or (entry.committedAt ~= nil and not ValueValidator.isNonNegativeInteger(entry.committedAt)) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.custody_journal.entry")
	end
	local writeSetValidation = CustodyWriteSetValidator.validate(entry.writeSet)
	if not writeSetValidation.ok then return writeSetValidation end
	if entry.writeSet.operationId ~= entry.operationId or entry.stagedAt < entry.writeSet.preparedAt then
		return Result.err(ErrorCodes.CONFLICT, "error.custody_journal.link")
	end
	if entry.status == CustodyJournalTypes.Statuses.Pending then
		if entry.committedAt ~= nil then
			return Result.err(ErrorCodes.INVALID_STATE, "error.custody_journal.pending")
		end
	elseif entry.committedAt == nil or entry.committedAt < entry.stagedAt then
		return Result.err(ErrorCodes.INVALID_STATE, "error.custody_journal.committed")
	end
	return Result.ok(entry)
end

return table.freeze(CustodyJournalValidator)
