--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local TransactionTypes = require(Shared.Types.TransactionTypes)
local CanonicalValue = require(Shared.Util.CanonicalValue)
local DeepFreeze = require(Shared.Util.DeepFreeze)
local ErrorCodes = require(Shared.Util.ErrorCodes)
local Id = require(Shared.Util.Id)
local Result = require(Shared.Util.Result)

local CustodySnapshotHydrationService = {}
CustodySnapshotHydrationService.__index = CustodySnapshotHydrationService

local function summary(snapshot: any): any
	return {
		operationId = snapshot.operationId,
		vehicleId = snapshot.journalEntry.writeSet.vehicleId,
		partCount = #snapshot.journalEntry.writeSet.partRecords,
		journalStatus = snapshot.journalEntry.status,
		transactionStatus = snapshot.transactionRecord.status,
	}
end

local function hydratedOutcome(snapshot: any): any?
	local transaction = snapshot.transactionRecord
	if transaction.status == TransactionTypes.Statuses.Pending then return nil end
	if transaction.status == TransactionTypes.Statuses.Committed then
		return Result.ok(DeepFreeze.copy(snapshot.journalEntry.writeSet))
	end
	return Result.err(transaction.resultCode, "error.custody_snapshot.persisted_failure")
end

function CustodySnapshotHydrationService.new(options: any)
	assert(type(options) == "table", "options required")
	assert(type(options.snapshotRepository) == "table"
		and type(options.snapshotRepository.load) == "function", "valid snapshotRepository required")
	assert(type(options.custodyJournal) == "table"
		and type(options.custodyJournal.validateHydration) == "function"
		and type(options.custodyJournal.hydrate) == "function", "hydratable custodyJournal required")
	assert(type(options.provenanceLedger) == "table"
		and type(options.provenanceLedger.validateRecoveryRegistration) == "function"
		and type(options.provenanceLedger.registerRecovery) == "function"
		and type(options.provenanceLedger.usesCustodyJournal) == "function"
		and options.provenanceLedger:usesCustodyJournal(options.custodyJournal), "ledger and custodyJournal must match")
	assert(type(options.custodyTransferService) == "table"
		and type(options.custodyTransferService.validateTransactionHydration) == "function"
		and type(options.custodyTransferService.hydrateTransaction) == "function"
		and type(options.custodyTransferService.reconcileRecoveredTransfer) == "function"
		and type(options.custodyTransferService.usesProvenanceLedger) == "function"
		and type(options.custodyTransferService.hasCustodyRecoveryService) == "function"
		and options.custodyTransferService:usesProvenanceLedger(options.provenanceLedger)
		and options.custodyTransferService:hasCustodyRecoveryService(), "recovery-enabled transfer service and provenanceLedger must match")
	local self = setmetatable({}, CustodySnapshotHydrationService)
	self._repository = options.snapshotRepository
	self._journal = options.custodyJournal
	self._ledger = options.provenanceLedger
	self._transferService = options.custodyTransferService
	self._hydratedOperations = {}
	return self
end

function CustodySnapshotHydrationService:hydrate(operationId: string)
	if not Id.isOperationId(operationId) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.custody_snapshot.operation")
	end
	local loaded = self._repository:load(operationId)
	if not loaded.ok then return loaded end
	local snapshot = loaded.value
	local fingerprint = CanonicalValue.encode(snapshot)
	local previousFingerprint = self._hydratedOperations[operationId]
	if previousFingerprint ~= nil then
		if previousFingerprint ~= fingerprint then
			return Result.err(ErrorCodes.CONFLICT, "error.custody_snapshot.hydration_conflict")
		end
		local replay = Result.ok(DeepFreeze.copy(summary(snapshot)))
		replay.replayed = true
		return replay
	end
	local outcome = hydratedOutcome(snapshot)

	-- Every target is checked before the first authoritative in-memory mutation.
	local journalPreflight = self._journal:validateHydration(snapshot.journalEntry)
	if not journalPreflight.ok then return journalPreflight end
	local ledgerPreflight = self._ledger:validateRecoveryRegistration(snapshot.baselineRecovery)
	if not ledgerPreflight.ok then return ledgerPreflight end
	local transactionPreflight = self._transferService:validateTransactionHydration(snapshot.transactionRecord, outcome)
	if not transactionPreflight.ok then return transactionPreflight end

	local journalHydration = self._journal:hydrate(snapshot.journalEntry)
	if not journalHydration.ok then return journalHydration end
	local ledgerHydration = self._ledger:registerRecovery(snapshot.baselineRecovery)
	if not ledgerHydration.ok then return ledgerHydration end
	local transactionHydration = self._transferService:hydrateTransaction(snapshot.transactionRecord, outcome)
	if not transactionHydration.ok then return transactionHydration end
	self._hydratedOperations[operationId] = fingerprint

	local result = Result.ok(DeepFreeze.copy(summary(snapshot)))
	if journalHydration.replayed and ledgerHydration.replayed and transactionHydration.replayed then
		result.replayed = true
	else
		result.hydrated = true
	end
	return result
end

function CustodySnapshotHydrationService:hydrateAndReconcile(operationId: string)
	local hydration = self:hydrate(operationId)
	if not hydration.ok then return hydration end
	local reconciled = self._transferService:reconcileRecoveredTransfer(operationId)
	if not reconciled.ok then return reconciled end
	local result = Result.ok(DeepFreeze.copy({
		operationId = operationId,
		vehicleId = reconciled.value.vehicleId,
		partCount = #reconciled.value.partRecords,
		transactionStatus = TransactionTypes.Statuses.Committed,
		writeSet = reconciled.value,
	}))
	if hydration.replayed and reconciled.replayed then result.replayed = true end
	if reconciled.reconciled then result.reconciled = true end
	return result
end

return CustodySnapshotHydrationService
