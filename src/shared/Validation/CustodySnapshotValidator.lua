--!strict

local CustodySnapshotConfig = require(script.Parent.Parent.Config.CustodySnapshotConfig)
local CustodyJournalTypes = require(script.Parent.Parent.Types.CustodyJournalTypes)
local CustodySnapshotTypes = require(script.Parent.Parent.Types.CustodySnapshotTypes)
local TransactionTypes = require(script.Parent.Parent.Types.TransactionTypes)
local CanonicalValue = require(script.Parent.Parent.Util.CanonicalValue)
local ErrorCodes = require(script.Parent.Parent.Util.ErrorCodes)
local Id = require(script.Parent.Parent.Util.Id)
local Result = require(script.Parent.Parent.Util.Result)
local TransactionFingerprint = require(script.Parent.Parent.Util.TransactionFingerprint)
local ValueValidator = require(script.Parent.ValueValidator)
local CustodyJournalValidator = require(script.Parent.CustodyJournalValidator)
local RecoveryResultValidator = require(script.Parent.RecoveryResultValidator)
local TransactionValidator = require(script.Parent.TransactionValidator)

local CustodySnapshotValidator = {}

local SNAPSHOT_KEYS = {
	schemaVersion = true,
	operationId = true,
	baselineRecovery = true,
	journalEntry = true,
	transactionRecord = true,
	capturedAt = true,
}

local function hasOnlyKeys(value: any): boolean
	if type(value) ~= "table" then return false end
	for key in value do
		if type(key) ~= "string" or not SNAPSHOT_KEYS[key] then return false end
	end
	return true
end

local function copy(value: any): any
	if type(value) ~= "table" then return value end
	local result = {}
	for key, child in value do result[copy(key)] = copy(child) end
	return result
end

local function recordsById(records: {any}): {[string]: any}
	local result = {}
	for _, record in records do result[record.uid] = record end
	return result
end

local function eventsByEntityId(events: {any}): {[string]: any}
	local result = {}
	for _, event in events do result[event.entityId] = event end
	return result
end

local function projectVehicle(record: any, event: any, operationId: string): any
	local projected = copy(record)
	projected.ownerUserId = event.ownerUserIdAfter
	table.insert(projected.provenance.historyEventIds, event.eventId)
	projected.updatedAt = math.max(projected.updatedAt, event.recordedAt)
	projected.marketData.previousOwnerCount += 1
	if projected.lockedByOperationId == operationId then projected.lockedByOperationId = nil end
	return projected
end

local function projectPart(record: any, event: any, operationId: string): any
	local projected = copy(record)
	projected.location.ownerUserId = event.ownerUserIdAfter
	table.insert(projected.provenance.historyEventIds, event.eventId)
	projected.updatedAt = math.max(projected.updatedAt, event.recordedAt)
	projected.marketData.previousOwnerCount += 1
	if projected.lockedByOperationId == operationId then projected.lockedByOperationId = nil end
	return projected
end

local function transactionRequest(writeSet: any): any
	local partIds = {}
	for _, partRecord in writeSet.partRecords do partIds[partRecord.uid] = true end
	return {
		operationId = writeSet.operationId,
		transactionDefinitionId = "vehicle_custody_transfer",
		intentDefinitionId = "server_transfer_vehicle_bundle",
		actorUserId = writeSet.actorUserId,
		createdAt = writeSet.preparedAt,
		payload = {
			vehicleId = writeSet.vehicleId,
			expectedOwnerUserId = writeSet.ownerUserIdBefore,
			newOwnerUserId = writeSet.ownerUserIdAfter,
			partIds = partIds,
		},
	}
end

local function validateTransactionLink(snapshot: any, writeSet: any)
	local transaction = snapshot.transactionRecord
	local status = transaction.status
	local recoverableFailure = status == TransactionTypes.Statuses.Failed
		and (transaction.resultCode == ErrorCodes.PERSISTENCE_UNAVAILABLE
			or transaction.resultCode == ErrorCodes.RECOVERY_REQUIRED)
	if status ~= TransactionTypes.Statuses.Pending
		and status ~= TransactionTypes.Statuses.Committed
		and not recoverableFailure then
		return Result.err(ErrorCodes.INVALID_STATE, "error.custody_snapshot.transaction_state")
	end
	if transaction.operationId ~= snapshot.operationId
		or transaction.transactionDefinitionId ~= "vehicle_custody_transfer"
		or transaction.intentDefinitionId ~= "server_transfer_vehicle_bundle"
		or transaction.actorUserId ~= writeSet.actorUserId
		or transaction.relatedVehicleId ~= writeSet.vehicleId
		or transaction.relatedPartId ~= nil
		or transaction.currencyDefinitionId ~= nil
		or transaction.delta ~= nil
		or transaction.balanceBefore ~= nil
		or transaction.balanceAfter ~= nil
		or transaction.requestFingerprint ~= TransactionFingerprint.fromRequest(transactionRequest(writeSet)) then
		return Result.err(ErrorCodes.CONFLICT, "error.custody_snapshot.transaction_link")
	end
	if transaction.startedAt > writeSet.preparedAt
		or (transaction.completedAt ~= nil and transaction.completedAt < writeSet.preparedAt)
		or snapshot.capturedAt < transaction.startedAt
		or (transaction.completedAt ~= nil and snapshot.capturedAt < transaction.completedAt) then
		return Result.err(ErrorCodes.CONFLICT, "error.custody_snapshot.transaction_time")
	end
	local journalStatus = snapshot.journalEntry.status
	if status == TransactionTypes.Statuses.Committed and journalStatus ~= CustodyJournalTypes.Statuses.Committed then
		return Result.err(ErrorCodes.INVALID_STATE, "error.custody_snapshot.unacknowledged_commit")
	end
	if transaction.resultCode == ErrorCodes.RECOVERY_REQUIRED
		and journalStatus ~= CustodyJournalTypes.Statuses.Committed then
		return Result.err(ErrorCodes.INVALID_STATE, "error.custody_snapshot.recovery_evidence")
	end
	return Result.ok(true)
end

function CustodySnapshotValidator.validate(snapshot: any)
	if not hasOnlyKeys(snapshot)
		or snapshot.schemaVersion ~= CustodySnapshotTypes.CURRENT_SCHEMA_VERSION
		or not Id.isOperationId(snapshot.operationId)
		or not ValueValidator.isNonNegativeInteger(snapshot.capturedAt) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.custody_snapshot.identity")
	end

	local recoveryValidation = RecoveryResultValidator.validate(snapshot.baselineRecovery)
	if not recoveryValidation.ok then return recoveryValidation end
	local journalValidation = CustodyJournalValidator.validate(snapshot.journalEntry)
	if not journalValidation.ok then return journalValidation end
	local transactionValidation = TransactionValidator.validateRecord(snapshot.transactionRecord)
	if not transactionValidation.ok then return transactionValidation end

	local recovery = snapshot.baselineRecovery
	local journal = snapshot.journalEntry
	local writeSet = journal.writeSet
	if snapshot.operationId ~= journal.operationId
		or recovery.auditId == snapshot.operationId
		or recovery.playerUserId ~= writeSet.ownerUserIdBefore
		or recovery.vehicleRecord.uid ~= writeSet.vehicleId
		or #recovery.partRecords > CustodySnapshotConfig.MaxPartRecords
		or #recovery.partRecords ~= #writeSet.partRecords
		or recovery.createdAt > snapshot.transactionRecord.startedAt
		or snapshot.capturedAt < journal.stagedAt
		or (journal.committedAt ~= nil and snapshot.capturedAt < journal.committedAt) then
		return Result.err(ErrorCodes.CONFLICT, "error.custody_snapshot.bundle_link")
	end

	local baselineVehicle = recovery.vehicleRecord
	local baselineParts = recordsById(recovery.partRecords)
	local destinationParts = recordsById(writeSet.partRecords)
	local transferEvents = eventsByEntityId(writeSet.events)
	local vehicleEvent = transferEvents[baselineVehicle.uid]
	if vehicleEvent == nil
		or not CanonicalValue.equals(projectVehicle(baselineVehicle, vehicleEvent, snapshot.operationId), writeSet.vehicleRecord) then
		return Result.err(ErrorCodes.CONFLICT, "error.custody_snapshot.vehicle_projection")
	end

	for slotDefinitionId, partId in baselineVehicle.installedPartIds do
		local baselinePart = baselineParts[partId]
		local destinationPart = destinationParts[partId]
		local event = transferEvents[partId]
		if baselinePart == nil or destinationPart == nil or event == nil
			or baselinePart.location.slotDefinitionId ~= slotDefinitionId
			or writeSet.vehicleRecord.installedPartIds[slotDefinitionId] ~= partId
			or not CanonicalValue.equals(projectPart(baselinePart, event, snapshot.operationId), destinationPart) then
			return Result.err(ErrorCodes.CONFLICT, "error.custody_snapshot.part_projection")
		end
	end
	for partId in destinationParts do
		if baselineParts[partId] == nil then
			return Result.err(ErrorCodes.CONFLICT, "error.custody_snapshot.extra_part")
		end
	end

	local transactionLink = validateTransactionLink(snapshot, writeSet)
	if not transactionLink.ok then return transactionLink end
	return Result.ok({
		operationId = snapshot.operationId,
		vehicleId = writeSet.vehicleId,
		partCount = #writeSet.partRecords,
		transactionStatus = snapshot.transactionRecord.status,
		journalStatus = journal.status,
	})
end

return table.freeze(CustodySnapshotValidator)
