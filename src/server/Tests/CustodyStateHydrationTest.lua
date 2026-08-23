--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local BuildConfig = require(Shared.Config.BuildConfig)
local FeatureFlags = require(Shared.Config.FeatureFlags)
local ContentRegistry = require(Shared.Definitions.ContentRegistry)
local CustodyRecoveryTypes = require(Shared.Types.CustodyRecoveryTypes)
local ProvenanceTypes = require(Shared.Types.ProvenanceTypes)
local TransactionTypes = require(Shared.Types.TransactionTypes)
local ErrorCodes = require(Shared.Util.ErrorCodes)
local Result = require(Shared.Util.Result)
local CustodyRecoveryOutcomeValidator = require(Shared.Validation.CustodyRecoveryOutcomeValidator)
local TransactionValidator = require(Shared.Validation.TransactionValidator)
local MemoryCustodyJournalAdapter = require(script.Parent.Parent.Adapters.MemoryCustodyJournalAdapter)
local MemoryPersistenceAdapter = require(script.Parent.Parent.Adapters.MemoryPersistenceAdapter)
local WreckPoolRegistry = require(script.Parent.Parent.Definitions.WreckPoolRegistry)
local CustodyRecoveryService = require(script.Parent.Parent.Services.CustodyRecoveryService)
local CustodyTransferService = require(script.Parent.Parent.Services.CustodyTransferService)
local ProvenanceLedgerService = require(script.Parent.Parent.Services.ProvenanceLedgerService)
local RecoveryGenerationService = require(script.Parent.Parent.Services.RecoveryGenerationService)
local SalvageGuaranteeService = require(script.Parent.Parent.Services.SalvageGuaranteeService)
local TransactionBoundary = require(script.Parent.Parent.Services.TransactionBoundary)

local CustodyStateHydrationTest = {}

local GENESIS_OPERATION = "op_50000000-0000-4000-8000-000000000001"
local NORMAL_TRANSFER_OPERATION = "op_50000000-0000-4000-8000-000000000002"
local ACK_FAILURE_OPERATION = "op_50000000-0000-4000-8000-000000000003"
local FINAL_SINK_FAILURE_OPERATION = "op_50000000-0000-4000-8000-000000000004"
local GENERIC_COMMITTED_OPERATION = "op_50000000-0000-4000-8000-000000000010"
local GENERIC_FAILED_OPERATION = "op_50000000-0000-4000-8000-000000000011"
local GENERIC_REJECTED_OPERATION = "op_50000000-0000-4000-8000-000000000012"
local SESSION_ID = "session_50000000-0000-4000-8000-000000000001"

local function copy(value: any): any
	if type(value) ~= "table" then return value end
	local result = {}
	for key, child in value do result[copy(key)] = copy(child) end
	return result
end

local function generatedRecovery()
	for seed = 1_101, 1_300 do
		local generated = RecoveryGenerationService.generate(WreckPoolRegistry.byId.collector_recovery, {
			operationId = GENESIS_OPERATION,
			playerUserId = 123,
			seed = seed,
			timestamp = 110_000,
			guaranteeState = SalvageGuaranteeService.createState(),
		}, ContentRegistry)
		if generated.ok and #generated.value.partRecords >= 3 then return generated.value end
	end
	error("hydration fixture must generate at least three installed parts", 2)
end

local function transferRequest(operationId: string, vehicleId: string, newOwnerUserId: number?)
	return {
		operationId = operationId,
		actorUserId = 123,
		vehicleId = vehicleId,
		expectedOwnerUserId = 123,
		newOwnerUserId = newOwnerUserId or 456,
	}
end

local function genericRequest(operationId: string, vehicleId: string, newOwnerUserId: number?)
	return {
		operationId = operationId,
		transactionDefinitionId = "vehicle_custody_transfer",
		intentDefinitionId = "server_transfer_vehicle_bundle",
		actorUserId = 123,
		createdAt = 110_100,
		payload = {
			vehicleId = vehicleId,
			expectedOwnerUserId = 123,
			newOwnerUserId = newOwnerUserId or 456,
			partIds = {},
		},
	}
end

local function allHistoriesHaveCount(ledger: any, recovery: any, expectedCount: number): boolean
	local vehicleHistory = ledger:getHistory(ProvenanceTypes.EntityTypes.Vehicle, recovery.vehicleRecord.uid)
	if not vehicleHistory.ok or #vehicleHistory.value ~= expectedCount then return false end
	for _, partRecord in recovery.partRecords do
		local partHistory = ledger:getHistory(ProvenanceTypes.EntityTypes.Part, partRecord.uid)
		if not partHistory.ok or #partHistory.value ~= expectedCount then return false end
	end
	return true
end

local function persistTransaction(adapter: any, record: any)
	local saved = adapter:appendTransaction("profile_123", record, SESSION_ID)
	if not saved.ok then error(saved.code, 2) end
end

function CustodyStateHydrationTest.run(): number
	local checks = 0
	local function check(condition: boolean, message: string)
		if not condition then error(message, 2) end
		checks += 1
	end

	check(BuildConfig.BuildVersion == "0.4.5-custody-state-hydration"
		or BuildConfig.BuildVersion == "0.4.6-custody-snapshot-repository"
		or BuildConfig.BuildVersion == "0.4.7-custody-startup-recovery"
		or BuildConfig.BuildVersion == "0.4.8-custody-recovery-lease", "custody hydration build must remain on an approved descendant")
	check((BuildConfig.FeatureFlagVersion == 9 or BuildConfig.FeatureFlagVersion == 10 or BuildConfig.FeatureFlagVersion == 11 or BuildConfig.FeatureFlagVersion == 12)
		and FeatureFlags.CustodyStateHydrationInfrastructure, "custody hydration infrastructure must remain versioned and enabled")
	check(not FeatureFlags.RemoteEndpoints and not FeatureFlags.Persistence and not FeatureFlags.EconomyMutations, "hydration slice must not enable remotes, real persistence, or economy mutation")
	check(CustodyRecoveryTypes.CURRENT_SCHEMA_VERSION == 1, "custody recovery outcome must be schema-versioned")

	local recovery = generatedRecovery()

	-- Recovery output is a closed authenticated contract suitable for transaction reconciliation.
	local normalJournal = MemoryCustodyJournalAdapter.new({ clock = function() return 110_100 end })
	local normalLedger = ProvenanceLedgerService.new({
		clock = function() return 110_100 end,
		custodyJournal = normalJournal,
	})
	check(normalLedger:registerRecovery(recovery).ok, "normal hydration fixture must register")
	local normalService = CustodyTransferService.new({
		provenanceLedger = normalLedger,
		clock = function() return 110_100 end,
	})
	local normalTransfer = normalService:transferVehicleBundle(
		transferRequest(NORMAL_TRANSFER_OPERATION, recovery.vehicleRecord.uid),
		recovery.vehicleRecord,
		recovery.partRecords
	)
	check(normalTransfer.ok, "normal custody fixture must commit")
	local normalRecoveryService = CustodyRecoveryService.new({
		custodyJournal = normalJournal,
		provenanceLedger = normalLedger,
	})
	check(normalRecoveryService:usesProvenanceLedger(normalLedger), "recovery service must expose its exact ledger binding")
	local mismatchedRecoveryConstruction = pcall(function()
		CustodyRecoveryService.new({
			custodyJournal = MemoryCustodyJournalAdapter.new(),
			provenanceLedger = normalLedger,
		})
	end)
	check(not mismatchedRecoveryConstruction, "recovery service cannot mix a ledger and unrelated journal")
	local mismatchedTransferConstruction = pcall(function()
		CustodyTransferService.new({
			provenanceLedger = ProvenanceLedgerService.new(),
			custodyRecoveryService = normalRecoveryService,
		})
	end)
	check(not mismatchedTransferConstruction, "transfer service cannot mix an unrelated recovery ledger")
	local preview = normalRecoveryService:preview(NORMAL_TRANSFER_OPERATION)
	check(preview.ok and preview.value.status == "Committed", "recovery preview must validate without applying")
	check(table.isfrozen(preview.value) and table.isfrozen(preview.value.writeSet), "recovery preview must be immutable")
	local recoveredOutcome = normalRecoveryService:recover(NORMAL_TRANSFER_OPERATION)
	check(recoveredOutcome.ok and recoveredOutcome.replayed, "already committed normal transfer must recover as replay")
	check(CustodyRecoveryOutcomeValidator.validate(recoveredOutcome.value).ok, "recovery outcome must validate")
	check(recoveredOutcome.value.schemaVersion == 1
		and recoveredOutcome.value.ledgerReplayed
		and recoveredOutcome.value.journalReplayed, "recovery outcome must expose exact replay state")
	local injectedRecovery = copy(recoveredOutcome.value)
	injectedRecovery.clientValue = 999
	check(not CustodyRecoveryOutcomeValidator.validate(injectedRecovery).ok, "recovery outcome must reject unknown fields")
	local wrongRecoveryVersion = copy(recoveredOutcome.value)
	wrongRecoveryVersion.schemaVersion += 1
	check(not CustodyRecoveryOutcomeValidator.validate(wrongRecoveryVersion).ok, "future recovery outcome schema must fail")
	local detachedRecovery = copy(recoveredOutcome.value)
	detachedRecovery.operationId = ACK_FAILURE_OPERATION
	check(CustodyRecoveryOutcomeValidator.validate(detachedRecovery).code == ErrorCodes.CONFLICT, "recovery operation must match embedded write set")
	local malformedReplayState = copy(recoveredOutcome.value)
	malformedReplayState.ledgerReplayed = "yes"
	check(not CustodyRecoveryOutcomeValidator.validate(malformedReplayState).ok, "recovery replay state must be boolean")

	-- Transaction records and requests are closed, hydrate exactly, and replay without handler execution.
	local genericBoundary = TransactionBoundary.new({ clock = function() return 110_110 end })
	local committedRequest = genericRequest(GENERIC_COMMITTED_OPERATION, recovery.vehicleRecord.uid)
	local committedOutcome = Result.ok({ settlement = "committed" })
	check(genericBoundary:execute(committedRequest, nil, function() return committedOutcome end).ok, "generic committed fixture must execute")
	local committedRecord = genericBoundary:getRecord(GENERIC_COMMITTED_OPERATION).value
	check(TransactionValidator.validateRecord(committedRecord).ok, "generic committed transaction must validate")
	local injectedRequest = copy(committedRequest)
	injectedRequest.clientPrice = 1
	check(not TransactionValidator.validateRequest(injectedRequest).ok, "transaction request must reject unknown top-level fields")
	local injectedRecord = copy(committedRecord)
	injectedRecord.serverBypass = true
	check(not TransactionValidator.validateRecord(injectedRecord).ok, "transaction record must reject unknown fields")
	local hydratedBoundary = TransactionBoundary.new({ clock = function() return 110_120 end })
	local hydrated = hydratedBoundary:hydrate(committedRecord, committedOutcome)
	check(hydrated.ok and hydrated.hydrated and hydrated.value.status == TransactionTypes.Statuses.Committed, "committed transaction must hydrate")
	local hydrationReplay = hydratedBoundary:hydrate(committedRecord, committedOutcome)
	check(hydrationReplay.ok and hydrationReplay.replayed, "exact transaction hydration must replay")
	local replayHandlerCalls = 0
	local hydratedExecution = hydratedBoundary:execute(committedRequest, nil, function()
		replayHandlerCalls += 1
		return Result.ok(true)
	end)
	check(hydratedExecution.ok and hydratedExecution.replayed and replayHandlerCalls == 0, "hydrated committed transaction must replay without executing")
	check(hydratedBoundary:hydrate(committedRecord, Result.ok({ settlement = "different" })).code == ErrorCodes.CONFLICT, "changed hydrated outcome must conflict")
	local failedRecord = copy(committedRecord)
	failedRecord.operationId = GENERIC_FAILED_OPERATION
	failedRecord.status = TransactionTypes.Statuses.Failed
	failedRecord.resultCode = ErrorCodes.PERSISTENCE_UNAVAILABLE
	local failedRequest = copy(committedRequest)
	failedRequest.operationId = GENERIC_FAILED_OPERATION
	local failedOutcome = Result.err(ErrorCodes.PERSISTENCE_UNAVAILABLE, "error.test.persistence")
	local failedHydrationBoundary = TransactionBoundary.new({ clock = function() return 110_130 end })
	check(failedHydrationBoundary:hydrate(failedRecord, failedOutcome).ok, "failed persistent transaction must hydrate with matching failure")
	check(failedHydrationBoundary:hydrate(failedRecord, Result.err(ErrorCodes.INTERNAL_FAILURE, "error.test")).code == ErrorCodes.VALIDATION_FAILED, "failure hydration must match the persisted result code")
	local pendingRecord = copy(committedRecord)
	pendingRecord.status = TransactionTypes.Statuses.Pending
	pendingRecord.completedAt = nil
	pendingRecord.resultCode = nil
	local pendingBoundary = TransactionBoundary.new({ clock = function() return 110_140 end })
	check(pendingBoundary:hydrate(pendingRecord, nil).ok, "pending transaction must hydrate without a fabricated outcome")
	check(pendingBoundary:hydrate(pendingRecord, committedOutcome).code == ErrorCodes.VALIDATION_FAILED, "pending hydration cannot fabricate a completed outcome")
	check(pendingBoundary:reconcileCommitted(committedRequest, committedOutcome, nil).code == ErrorCodes.VALIDATION_FAILED, "reconciliation requires an evidence policy")
	check(pendingBoundary:reconcileCommitted(committedRequest, committedOutcome, { validateEvidence = function() return false end }).code == ErrorCodes.UNAUTHORIZED, "rejected evidence must not commit")
	check(pendingBoundary:getRecord(GENERIC_COMMITTED_OPERATION).value.status == TransactionTypes.Statuses.Pending, "rejected evidence must preserve pending state")
	local changedCommittedRequest = genericRequest(GENERIC_COMMITTED_OPERATION, recovery.vehicleRecord.uid, 789)
	check(pendingBoundary:validateReconciliationRequest(changedCommittedRequest).code == ErrorCodes.CONFLICT, "changed request cannot reconcile hydrated operation")
	local reconciledGeneric = pendingBoundary:reconcileCommitted(committedRequest, committedOutcome, { validateEvidence = function() return true end })
	check(reconciledGeneric.ok and reconciledGeneric.reconciled, "accepted evidence must reconcile pending transaction")
	check(pendingBoundary:getRecord(GENERIC_COMMITTED_OPERATION).value.status == TransactionTypes.Statuses.Committed, "reconciled transaction must become committed")
	local reconciledGenericReplay = pendingBoundary:reconcileCommitted(committedRequest, committedOutcome, { validateEvidence = function() return true end })
	check(reconciledGenericReplay.ok and reconciledGenericReplay.replayed, "exact reconciliation must replay")
	check(pendingBoundary:reconcileCommitted(committedRequest, Result.ok({ settlement = "different" }), { validateEvidence = function() return true end }).code == ErrorCodes.CONFLICT, "committed reconciliation cannot replace its outcome")

	-- A failed final record sink rolls the in-memory transaction record back to Pending.
	local rollbackBoundary = TransactionBoundary.new({
		clock = function() return 110_150 end,
		onRecord = function(record)
			if record.status ~= TransactionTypes.Statuses.Pending then
				return Result.err(ErrorCodes.PERSISTENCE_UNAVAILABLE, "error.test.final_record_sink")
			end
		end,
	})
	local rollbackResult = rollbackBoundary:execute(genericRequest(GENERIC_REJECTED_OPERATION, recovery.vehicleRecord.uid), nil, function()
		return Result.ok({ settlement = "committed" })
	end)
	check(rollbackResult.code == ErrorCodes.PERSISTENCE_UNAVAILABLE, "final record sink outage must surface")
	check(rollbackBoundary:getRecord(GENERIC_REJECTED_OPERATION).value.status == TransactionTypes.Statuses.Pending, "failed final record write must restore prior pending state")
	local clockCalls = 0
	local clockFailureBoundary = TransactionBoundary.new({ clock = function()
		clockCalls += 1
		if clockCalls > 1 then error("simulated clock outage") end
		return 110_155
	end })
	local clockFailure = clockFailureBoundary:execute(genericRequest(GENERIC_FAILED_OPERATION, recovery.vehicleRecord.uid), nil, function()
		return Result.ok({ settlement = "committed" })
	end)
	check(clockFailure.code == ErrorCodes.RECOVERY_REQUIRED, "completion clock outage must require explicit reconciliation")
	local clockFailureRecord = clockFailureBoundary:getRecord(GENERIC_FAILED_OPERATION)
	check(clockFailureRecord.value.status == TransactionTypes.Statuses.Failed
		and clockFailureRecord.value.resultCode == ErrorCodes.RECOVERY_REQUIRED, "clock outage must leave an auditable recoverable record")
	local clockRecoveryBoundary = TransactionBoundary.new({ clock = function() return 110_156 end })
	check(clockRecoveryBoundary:hydrate(clockFailureRecord.value, clockFailure).ok, "recoverable clock failure must hydrate")
	local clockReconciled = clockRecoveryBoundary:reconcileCommitted(
		genericRequest(GENERIC_FAILED_OPERATION, recovery.vehicleRecord.uid),
		Result.ok({ settlement = "committed" }),
		{ validateEvidence = function() return true end }
	)
	check(clockReconciled.ok and clockReconciled.reconciled, "validated evidence must reconcile a completion-clock failure")
	local startClockFailureBoundary = TransactionBoundary.new({ clock = function() error("simulated start clock outage") end })
	local startClockFailure = startClockFailureBoundary:execute(genericRequest(ACK_FAILURE_OPERATION, recovery.vehicleRecord.uid), nil, function()
		return Result.ok(true)
	end)
	check(startClockFailure.code == ErrorCodes.INTERNAL_FAILURE, "start clock outage must return a structured failure")
	check(startClockFailureBoundary:getRecord(ACK_FAILURE_OPERATION).code == ErrorCodes.NOT_FOUND, "start clock outage must not create a partial transaction")

	-- Memory persistence permits only validated transaction progression and explicit persistence-failure reconciliation.
	local transitionStore = MemoryPersistenceAdapter.new()
	check(transitionStore:acquireSession("profile_123", SESSION_ID, 110_000).ok, "transition store session must acquire")
	check(transitionStore:appendTransaction("profile_123", pendingRecord, SESSION_ID).ok, "transition store must accept pending record")
	check(transitionStore:appendTransaction("profile_123", pendingRecord, SESSION_ID).replayed, "exact persistent record write must replay")
	local persistentFailed = copy(pendingRecord)
	persistentFailed.status = TransactionTypes.Statuses.Failed
	persistentFailed.completedAt = 110_160
	persistentFailed.resultCode = ErrorCodes.PERSISTENCE_UNAVAILABLE
	check(transitionStore:appendTransaction("profile_123", persistentFailed, SESSION_ID).ok, "pending record may fail on persistence outage")
	local economicRewrite = copy(persistentFailed)
	economicRewrite.status = TransactionTypes.Statuses.Committed
	economicRewrite.resultCode = nil
	economicRewrite.currencyDefinitionId = "cash"
	economicRewrite.delta = 0
	economicRewrite.balanceBefore = 0
	economicRewrite.balanceAfter = 0
	check(transitionStore:appendTransaction("profile_123", economicRewrite, SESSION_ID).code == ErrorCodes.CONFLICT, "reconciliation cannot introduce new balance data")
	local staleCommit = copy(persistentFailed)
	staleCommit.status = TransactionTypes.Statuses.Committed
	staleCommit.completedAt -= 1
	staleCommit.resultCode = nil
	check(transitionStore:appendTransaction("profile_123", staleCommit, SESSION_ID).code == ErrorCodes.CONFLICT, "reconciliation completion time cannot move backward")
	local persistentCommitted = copy(persistentFailed)
	persistentCommitted.status = TransactionTypes.Statuses.Committed
	persistentCommitted.completedAt = 110_170
	persistentCommitted.resultCode = nil
	check(transitionStore:appendTransaction("profile_123", persistentCommitted, SESSION_ID).ok, "persistence failure may reconcile to committed")
	check(transitionStore:appendTransaction("profile_123", persistentFailed, SESSION_ID).code == ErrorCodes.CONFLICT, "committed record cannot regress to failed")
	local changedFingerprint = copy(persistentCommitted)
	changedFingerprint.requestFingerprint = "changed"
	check(transitionStore:appendTransaction("profile_123", changedFingerprint, SESSION_ID).code == ErrorCodes.CONFLICT, "persistent operation fingerprint cannot change")
	local rejectedPending = copy(pendingRecord)
	rejectedPending.operationId = GENERIC_REJECTED_OPERATION
	check(transitionStore:appendTransaction("profile_123", rejectedPending, SESSION_ID).ok, "second pending record must persist")
	local rejectedRecord = copy(rejectedPending)
	rejectedRecord.status = TransactionTypes.Statuses.Rejected
	rejectedRecord.completedAt = 110_180
	rejectedRecord.resultCode = ErrorCodes.UNAUTHORIZED
	check(transitionStore:appendTransaction("profile_123", rejectedRecord, SESSION_ID).ok, "pending record may become rejected")
	local forgedCommit = copy(rejectedRecord)
	forgedCommit.status = TransactionTypes.Statuses.Committed
	forgedCommit.resultCode = nil
	check(transitionStore:appendTransaction("profile_123", forgedCommit, SESSION_ID).code == ErrorCodes.CONFLICT, "rejected transaction cannot be rewritten as committed")

	-- Fresh-process hydration reconciles a Failed transaction after a journal acknowledgement outage.
	local persistence = MemoryPersistenceAdapter.new()
	check(persistence:acquireSession("profile_123", SESSION_ID, 110_000).ok, "reconciliation persistence session must acquire")
	local failureJournal = MemoryCustodyJournalAdapter.new({ clock = function() return 110_200 end })
	local rejectFirstAcknowledgement = true
	local journalProxy = {}
	function journalProxy:stage(writeSet: any) return failureJournal:stage(writeSet) end
	function journalProxy:get(operationId: string) return failureJournal:get(operationId) end
	function journalProxy:listPending() return failureJournal:listPending() end
	function journalProxy:markCommitted(operationId: string, expectedWriteSet: any)
		if rejectFirstAcknowledgement then
			rejectFirstAcknowledgement = false
			return Result.err(ErrorCodes.PERSISTENCE_UNAVAILABLE, "error.test.journal_acknowledgement")
		end
		return failureJournal:markCommitted(operationId, expectedWriteSet)
	end
	local sourceLedger = ProvenanceLedgerService.new({
		clock = function() return 110_200 end,
		custodyJournal = journalProxy,
	})
	check(sourceLedger:registerRecovery(recovery).ok, "failure source ledger must register")
	local sourceService = CustodyTransferService.new({
		provenanceLedger = sourceLedger,
		clock = function() return 110_200 end,
		onTransactionRecord = function(record) persistTransaction(persistence, record) end,
	})
	local failureRequest = transferRequest(ACK_FAILURE_OPERATION, recovery.vehicleRecord.uid)
	local failedTransfer = sourceService:transferVehicleBundle(failureRequest, recovery.vehicleRecord, recovery.partRecords)
	check(failedTransfer.code == ErrorCodes.PERSISTENCE_UNAVAILABLE, "journal acknowledgement outage must fail transaction")
	check(allHistoriesHaveCount(sourceLedger, recovery, 2), "source ledger must retain already-applied atomic bundle")
	check(failureJournal:get(ACK_FAILURE_OPERATION).value.status == "Pending", "failed acknowledgement must retain pending journal")
	local storedFailedRecord = persistence:getTransaction("profile_123", ACK_FAILURE_OPERATION, SESSION_ID)
	check(storedFailedRecord.ok and storedFailedRecord.value.status == TransactionTypes.Statuses.Failed, "failed transaction record must persist")

	local freshLedger = ProvenanceLedgerService.new({ custodyJournal = journalProxy })
	check(freshLedger:registerRecovery(recovery).ok, "fresh ledger must hydrate baseline lineage")
	local freshRecoveryService = CustodyRecoveryService.new({
		custodyJournal = journalProxy,
		provenanceLedger = freshLedger,
	})
	local freshService = CustodyTransferService.new({
		provenanceLedger = freshLedger,
		custodyRecoveryService = freshRecoveryService,
		clock = function() return 110_210 end,
		onTransactionRecord = function(record) persistTransaction(persistence, record) end,
	})
	local hydratedFailed = freshService:hydrateTransaction(storedFailedRecord.value, failedTransfer)
	check(hydratedFailed.ok and hydratedFailed.hydrated, "fresh transaction boundary must hydrate persisted failure")
	local reconciled = freshService:reconcileRecoveredTransfer(ACK_FAILURE_OPERATION)
	check(reconciled.ok and reconciled.reconciled, "validated journal recovery must reconcile failed transaction")
	check(allHistoriesHaveCount(freshLedger, recovery, 2), "fresh recovery must apply every entity exactly once")
	check(freshLedger:getCurrentOwner("Vehicle", recovery.vehicleRecord.uid).value == 456, "fresh recovery must restore destination ownership")
	check(failureJournal:get(ACK_FAILURE_OPERATION).value.status == "Committed", "reconciliation must acknowledge journal")
	local persistedCommit = persistence:getTransaction("profile_123", ACK_FAILURE_OPERATION, SESSION_ID)
	check(persistedCommit.ok and persistedCommit.value.status == TransactionTypes.Statuses.Committed and persistedCommit.value.resultCode == nil, "reconciled committed transaction must persist")
	local transferReplay = freshService:transferVehicleBundle(failureRequest, recovery.vehicleRecord, recovery.partRecords)
	check(transferReplay.ok and transferReplay.replayed, "exact transfer retry must replay reconciled outcome")
	check(allHistoriesHaveCount(freshLedger, recovery, 2), "reconciled retry must not duplicate lineage")
	local reconciliationReplay = freshService:reconcileRecoveredTransfer(ACK_FAILURE_OPERATION)
	check(reconciliationReplay.ok and reconciliationReplay.replayed, "exact recovery reconciliation must replay")
	local changedTargetRequest = transferRequest(ACK_FAILURE_OPERATION, recovery.vehicleRecord.uid, 789)
	check(freshService:transferVehicleBundle(changedTargetRequest, recovery.vehicleRecord, recovery.partRecords).code == ErrorCodes.CONFLICT, "changed transfer cannot reuse reconciled operation")
	for _, recoveredPart in reconciled.value.partRecords do
		local originalPart = nil
		for _, candidate in recovery.partRecords do if candidate.uid == recoveredPart.uid then originalPart = candidate break end end
		check(originalPart ~= nil and recoveredPart.originalFloat == originalPart.originalFloat, "transaction reconciliation must preserve permanent float")
	end

	-- Transaction preflight rejects a mismatched hydrated fingerprint before applying journal state.
	local mismatchLedger = ProvenanceLedgerService.new({ custodyJournal = failureJournal })
	check(mismatchLedger:registerRecovery(recovery).ok, "mismatch ledger must register baseline")
	local mismatchRecovery = CustodyRecoveryService.new({ custodyJournal = failureJournal, provenanceLedger = mismatchLedger })
	local mismatchService = CustodyTransferService.new({
		provenanceLedger = mismatchLedger,
		custodyRecoveryService = mismatchRecovery,
	})
	local mismatchRecord = copy(storedFailedRecord.value)
	mismatchRecord.requestFingerprint = "mismatched_fingerprint"
	check(mismatchService:hydrateTransaction(mismatchRecord, failedTransfer).ok, "schema-valid mismatch record must hydrate for adversarial test")
	check(mismatchService:reconcileRecoveredTransfer(ACK_FAILURE_OPERATION).code == ErrorCodes.CONFLICT, "journal cannot reconcile a different transaction fingerprint")
	check(allHistoriesHaveCount(mismatchLedger, recovery, 1), "transaction mismatch must fail before journal application")

	-- A persisted Pending record can reconcile from a journal already acknowledged before final record-sink failure.
	local pendingJournal = MemoryCustodyJournalAdapter.new({ clock = function() return 110_220 end })
	local pendingSourceLedger = ProvenanceLedgerService.new({
		clock = function() return 110_220 end,
		custodyJournal = pendingJournal,
	})
	check(pendingSourceLedger:registerRecovery(recovery).ok, "pending source ledger must register")
	local capturedPendingRecord = nil
	local pendingSourceService = CustodyTransferService.new({
		provenanceLedger = pendingSourceLedger,
		clock = function() return 110_220 end,
		onTransactionRecord = function(record)
			if record.status == TransactionTypes.Statuses.Pending then
				capturedPendingRecord = copy(record)
			else
				error("simulated final transaction sink failure")
			end
		end,
	})
	local pendingRequest = transferRequest(FINAL_SINK_FAILURE_OPERATION, recovery.vehicleRecord.uid)
	local pendingFailure = pendingSourceService:transferVehicleBundle(pendingRequest, recovery.vehicleRecord, recovery.partRecords)
	check(pendingFailure.code == ErrorCodes.PERSISTENCE_UNAVAILABLE, "final transaction sink failure must surface")
	check(capturedPendingRecord ~= nil and pendingSourceService:getTransaction(FINAL_SINK_FAILURE_OPERATION).value.status == TransactionTypes.Statuses.Pending, "failed final sink must preserve hydratable pending record")
	check(pendingJournal:get(FINAL_SINK_FAILURE_OPERATION).value.status == "Committed", "journal may already be committed before transaction record acknowledgement")
	local pendingFreshLedger = ProvenanceLedgerService.new({ custodyJournal = pendingJournal })
	check(pendingFreshLedger:registerRecovery(recovery).ok, "pending fresh ledger must register baseline")
	local pendingRecoveryService = CustodyRecoveryService.new({ custodyJournal = pendingJournal, provenanceLedger = pendingFreshLedger })
	local pendingFreshService = CustodyTransferService.new({
		provenanceLedger = pendingFreshLedger,
		custodyRecoveryService = pendingRecoveryService,
		clock = function() return 110_230 end,
	})
	check(pendingFreshService:hydrateTransaction(capturedPendingRecord, nil).ok, "fresh boundary must hydrate persisted pending record")
	local pendingReconciled = pendingFreshService:reconcileRecoveredTransfer(FINAL_SINK_FAILURE_OPERATION)
	check(pendingReconciled.ok and pendingReconciled.reconciled, "committed journal must reconcile pending transaction")
	check(allHistoriesHaveCount(pendingFreshLedger, recovery, 2), "pending transaction recovery must hydrate complete ledger bundle")
	check(pendingFreshService:getTransaction(FINAL_SINK_FAILURE_OPERATION).value.status == TransactionTypes.Statuses.Committed, "pending transaction must become committed after recovery evidence")
	check(CustodyTransferService.new({ provenanceLedger = pendingFreshLedger }):reconcileRecoveredTransfer(FINAL_SINK_FAILURE_OPERATION).code == ErrorCodes.PERSISTENCE_UNAVAILABLE, "reconciliation is disabled without an injected recovery service")

	return checks
end

return table.freeze(CustodyStateHydrationTest)
