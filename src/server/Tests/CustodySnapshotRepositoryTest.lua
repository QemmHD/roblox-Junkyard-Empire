--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local BuildConfig = require(Shared.Config.BuildConfig)
local CustodySnapshotConfig = require(Shared.Config.CustodySnapshotConfig)
local FeatureFlags = require(Shared.Config.FeatureFlags)
local ContentRegistry = require(Shared.Definitions.ContentRegistry)
local CustodySnapshotTypes = require(Shared.Types.CustodySnapshotTypes)
local ProvenanceTypes = require(Shared.Types.ProvenanceTypes)
local TransactionTypes = require(Shared.Types.TransactionTypes)
local CanonicalValue = require(Shared.Util.CanonicalValue)
local ErrorCodes = require(Shared.Util.ErrorCodes)
local Result = require(Shared.Util.Result)
local CustodySnapshotValidator = require(Shared.Validation.CustodySnapshotValidator)
local MemoryCustodyJournalAdapter = require(script.Parent.Parent.Adapters.MemoryCustodyJournalAdapter)
local MemoryCustodySnapshotRepository = require(script.Parent.Parent.Adapters.MemoryCustodySnapshotRepository)
local WreckPoolRegistry = require(script.Parent.Parent.Definitions.WreckPoolRegistry)
local CustodyRecoveryService = require(script.Parent.Parent.Services.CustodyRecoveryService)
local CustodySnapshotHydrationService = require(script.Parent.Parent.Services.CustodySnapshotHydrationService)
local CustodyTransferService = require(script.Parent.Parent.Services.CustodyTransferService)
local ProvenanceLedgerService = require(script.Parent.Parent.Services.ProvenanceLedgerService)
local RecoveryGenerationService = require(script.Parent.Parent.Services.RecoveryGenerationService)
local SalvageGuaranteeService = require(script.Parent.Parent.Services.SalvageGuaranteeService)

local CustodySnapshotRepositoryTest = {}

local GENESIS_OPERATION = "op_60000000-0000-4000-8000-000000000001"
local FAILED_TRANSFER_OPERATION = "op_60000000-0000-4000-8000-000000000002"
local PENDING_TRANSFER_OPERATION = "op_60000000-0000-4000-8000-000000000003"
local COMMITTED_TRANSFER_OPERATION = "op_60000000-0000-4000-8000-000000000004"

local function copy(value: any): any
	if type(value) ~= "table" then return value end
	local result = {}
	for key, child in value do result[copy(key)] = copy(child) end
	return result
end

local function generatedRecovery()
	for seed = 1_301, 1_500 do
		local generated = RecoveryGenerationService.generate(WreckPoolRegistry.byId.collector_recovery, {
			operationId = GENESIS_OPERATION,
			playerUserId = 123,
			seed = seed,
			timestamp = 120_000,
			guaranteeState = SalvageGuaranteeService.createState(),
		}, ContentRegistry)
		if generated.ok and #generated.value.partRecords >= 3 then return generated.value end
	end
	error("snapshot fixture must generate at least three installed parts", 2)
end

local function transferRequest(operationId: string, vehicleId: string)
	return {
		operationId = operationId,
		actorUserId = 123,
		vehicleId = vehicleId,
		expectedOwnerUserId = 123,
		newOwnerUserId = 456,
	}
end

local function sourceSnapshot(recovery: any, operationId: string, mode: string, timestamp: number)
	local journal = MemoryCustodyJournalAdapter.new({ clock = function() return timestamp end })
	local ledgerJournal: any = journal
	if mode == "Failed" then
		local proxy = {}
		function proxy:stage(writeSet: any) return journal:stage(writeSet) end
		function proxy:get(requestedOperationId: string) return journal:get(requestedOperationId) end
		function proxy:markCommitted(_: string, _: any)
			return Result.err(ErrorCodes.PERSISTENCE_UNAVAILABLE, "error.test.snapshot_acknowledgement")
		end
		ledgerJournal = proxy
	end
	local ledger = ProvenanceLedgerService.new({
		clock = function() return timestamp end,
		custodyJournal = ledgerJournal,
	})
	assert(ledger:registerRecovery(recovery).ok, "source snapshot baseline must register")
	local lastAcceptedRecord = nil
	local service = CustodyTransferService.new({
		provenanceLedger = ledger,
		clock = function() return timestamp end,
		onTransactionRecord = function(record)
			if mode == "Pending" and record.status ~= TransactionTypes.Statuses.Pending then
				error("simulated terminal record outage")
			end
			lastAcceptedRecord = copy(record)
		end,
	})
	local transfer = service:transferVehicleBundle(
		transferRequest(operationId, recovery.vehicleRecord.uid),
		recovery.vehicleRecord,
		recovery.partRecords
	)
	if mode == "Committed" then
		assert(transfer.ok, "committed snapshot source must succeed")
	elseif mode == "Pending" then
		assert(transfer.code == ErrorCodes.PERSISTENCE_UNAVAILABLE, "pending snapshot source must lose final record acknowledgement")
	else
		assert(transfer.code == ErrorCodes.PERSISTENCE_UNAVAILABLE, "failed snapshot source must lose journal acknowledgement")
	end
	local transaction = service:getTransaction(operationId)
	assert(transaction.ok and lastAcceptedRecord ~= nil, "source transaction must remain available")
	local entry = journal:get(operationId)
	assert(entry.ok, "source journal entry must remain available")
	return {
		schemaVersion = CustodySnapshotTypes.CURRENT_SCHEMA_VERSION,
		operationId = operationId,
		baselineRecovery = copy(recovery),
		journalEntry = copy(entry.value),
		transactionRecord = copy(transaction.value),
		capturedAt = timestamp + 10,
	}
end

local function runtime(repository: any, clockValue: number)
	local journal = MemoryCustodyJournalAdapter.new({ clock = function() return clockValue end })
	local ledger = ProvenanceLedgerService.new({
		clock = function() return clockValue end,
		custodyJournal = journal,
	})
	local recoveryService = CustodyRecoveryService.new({
		custodyJournal = journal,
		provenanceLedger = ledger,
	})
	local transferService = CustodyTransferService.new({
		provenanceLedger = ledger,
		custodyRecoveryService = recoveryService,
		clock = function() return clockValue end,
	})
	local hydrationService = CustodySnapshotHydrationService.new({
		snapshotRepository = repository,
		custodyJournal = journal,
		provenanceLedger = ledger,
		custodyTransferService = transferService,
	})
	return journal, ledger, transferService, hydrationService
end

local function historyCount(ledger: any, recovery: any, expectedCount: number): boolean
	local vehicleHistory = ledger:getHistory(ProvenanceTypes.EntityTypes.Vehicle, recovery.vehicleRecord.uid)
	if not vehicleHistory.ok or #vehicleHistory.value ~= expectedCount then return false end
	for _, partRecord in recovery.partRecords do
		local history = ledger:getHistory(ProvenanceTypes.EntityTypes.Part, partRecord.uid)
		if not history.ok or #history.value ~= expectedCount then return false end
	end
	return true
end

local function originalFloatsMatch(writeSet: any, recovery: any): boolean
	local baseline = {}
	for _, partRecord in recovery.partRecords do baseline[partRecord.uid] = partRecord.originalFloat end
	for _, partRecord in writeSet.partRecords do
		if baseline[partRecord.uid] ~= partRecord.originalFloat then return false end
	end
	return true
end

function CustodySnapshotRepositoryTest.run(): number
	local checks = 0
	local function check(condition: boolean, message: string)
		if not condition then error(message, 2) end
		checks += 1
	end

	check(BuildConfig.BuildVersion == "0.4.6-custody-snapshot-repository"
		or BuildConfig.BuildVersion == "0.4.7-custody-startup-recovery"
		or BuildConfig.BuildVersion == "0.4.8-custody-recovery-lease", "snapshot build must remain on an approved descendant")
	check((BuildConfig.FeatureFlagVersion == 10 or BuildConfig.FeatureFlagVersion == 11 or BuildConfig.FeatureFlagVersion == 12)
		and FeatureFlags.CustodySnapshotInfrastructure, "snapshot infrastructure must remain versioned and enabled")
	check(FeatureFlags.CustodyStateHydrationInfrastructure and FeatureFlags.CustodyJournalInfrastructure, "snapshot infrastructure must preserve parent custody flags")
	check(not FeatureFlags.RemoteEndpoints and not FeatureFlags.Persistence and not FeatureFlags.EconomyMutations, "snapshot slice must not enable remotes, real persistence, or economy mutation")
	check(CustodySnapshotTypes.CURRENT_SCHEMA_VERSION == 1, "custody snapshot must be schema-versioned")
	check(CustodySnapshotConfig.Version == 1 and CustodySnapshotConfig.MaxSnapshots == 64
		and CustodySnapshotConfig.MaxPartRecords == 64, "snapshot bounds must be configured")
	check(CanonicalValue.equals({ b = 2, a = 1 }, { a = 1, b = 2 }), "canonical values must ignore insertion order")
	check(not CanonicalValue.equals({ a = { value = 1 } }, { a = { value = 2 } }), "canonical values must preserve nested differences")

	local recovery = generatedRecovery()
	local failedSnapshot = sourceSnapshot(recovery, FAILED_TRANSFER_OPERATION, "Failed", 120_100)
	local pendingSnapshot = sourceSnapshot(recovery, PENDING_TRANSFER_OPERATION, "Pending", 120_200)
	local committedSnapshot = sourceSnapshot(recovery, COMMITTED_TRANSFER_OPERATION, "Committed", 120_300)
	check(failedSnapshot.transactionRecord.status == TransactionTypes.Statuses.Failed
		and failedSnapshot.journalEntry.status == "Pending", "failed fixture must represent a journal acknowledgement crash window")
	check(pendingSnapshot.transactionRecord.status == TransactionTypes.Statuses.Pending
		and pendingSnapshot.journalEntry.status == "Committed", "pending fixture must represent a final transaction-record crash window")
	check(committedSnapshot.transactionRecord.status == TransactionTypes.Statuses.Committed
		and committedSnapshot.journalEntry.status == "Committed", "committed fixture must represent acknowledged custody")
	local snapshotValidation = CustodySnapshotValidator.validate(failedSnapshot)
	check(snapshotValidation.ok and snapshotValidation.value.partCount == #recovery.partRecords, "complete failed snapshot must validate")
	check(CustodySnapshotValidator.validate(pendingSnapshot).ok, "complete pending snapshot must validate")
	check(CustodySnapshotValidator.validate(committedSnapshot).ok, "complete committed snapshot must validate")

	-- The closed snapshot rejects detached records, state escalation, and collectible mutation.
	local unknownField = copy(failedSnapshot)
	unknownField.clientOwner = 999
	check(not CustodySnapshotValidator.validate(unknownField).ok, "snapshot must reject unknown top-level fields")
	local futureVersion = copy(failedSnapshot)
	futureVersion.schemaVersion += 1
	check(not CustodySnapshotValidator.validate(futureVersion).ok, "future snapshot schema must fail closed")
	local wrongOperation = copy(failedSnapshot)
	wrongOperation.operationId = PENDING_TRANSFER_OPERATION
	check(CustodySnapshotValidator.validate(wrongOperation).code == ErrorCodes.CONFLICT, "snapshot operation must bind every record")
	local changedBaselineOwner = copy(failedSnapshot)
	changedBaselineOwner.baselineRecovery.playerUserId = 456
	check(not CustodySnapshotValidator.validate(changedBaselineOwner).ok, "baseline owner cannot be rewritten")
	local changedFloat = copy(failedSnapshot)
	changedFloat.journalEntry.writeSet.partRecords[1].originalFloat = math.min(1, changedFloat.journalEntry.writeSet.partRecords[1].originalFloat + 0.001)
	check(CustodySnapshotValidator.validate(changedFloat).code == ErrorCodes.CONFLICT, "snapshot projection must preserve permanent float")
	local changedMechanicalHealth = copy(failedSnapshot)
	changedMechanicalHealth.journalEntry.writeSet.partRecords[1].mechanicalHealth = math.max(0, changedMechanicalHealth.journalEntry.writeSet.partRecords[1].mechanicalHealth - 0.01)
	check(CustodySnapshotValidator.validate(changedMechanicalHealth).code == ErrorCodes.CONFLICT, "custody recovery cannot smuggle mechanical changes")
	local changedFingerprint = copy(failedSnapshot)
	changedFingerprint.transactionRecord.requestFingerprint = "forged"
	check(CustodySnapshotValidator.validate(changedFingerprint).code == ErrorCodes.CONFLICT, "snapshot transaction fingerprint must match the write set")
	local changedActor = copy(failedSnapshot)
	changedActor.transactionRecord.actorUserId = 456
	check(CustodySnapshotValidator.validate(changedActor).code == ErrorCodes.CONFLICT, "snapshot transaction actor must match custody evidence")
	local changedVehicleLink = copy(failedSnapshot)
	changedVehicleLink.transactionRecord.relatedVehicleId = nil
	check(CustodySnapshotValidator.validate(changedVehicleLink).code == ErrorCodes.CONFLICT, "snapshot transaction vehicle must match custody evidence")
	local economicProjection = copy(failedSnapshot)
	economicProjection.transactionRecord.currencyDefinitionId = "cash"
	economicProjection.transactionRecord.delta = 0
	economicProjection.transactionRecord.balanceBefore = 0
	economicProjection.transactionRecord.balanceAfter = 0
	check(CustodySnapshotValidator.validate(economicProjection).code == ErrorCodes.CONFLICT, "snapshot hydration cannot introduce currency settlement")
	local rejectedTransaction = copy(failedSnapshot)
	rejectedTransaction.transactionRecord.status = TransactionTypes.Statuses.Rejected
	rejectedTransaction.transactionRecord.resultCode = ErrorCodes.UNAUTHORIZED
	check(CustodySnapshotValidator.validate(rejectedTransaction).code == ErrorCodes.INVALID_STATE, "rejected transaction cannot carry custody recovery evidence")
	local unrelatedFailure = copy(failedSnapshot)
	unrelatedFailure.transactionRecord.resultCode = ErrorCodes.INTERNAL_FAILURE
	check(CustodySnapshotValidator.validate(unrelatedFailure).code == ErrorCodes.INVALID_STATE, "unrelated failure cannot be recovery-authorized")
	local unacknowledgedCommit = copy(failedSnapshot)
	unacknowledgedCommit.transactionRecord.status = TransactionTypes.Statuses.Committed
	unacknowledgedCommit.transactionRecord.resultCode = nil
	check(CustodySnapshotValidator.validate(unacknowledgedCommit).code == ErrorCodes.INVALID_STATE, "committed transaction requires committed journal evidence")
	local unsupportedClockRecovery = copy(failedSnapshot)
	unsupportedClockRecovery.transactionRecord.resultCode = ErrorCodes.RECOVERY_REQUIRED
	check(CustodySnapshotValidator.validate(unsupportedClockRecovery).code == ErrorCodes.INVALID_STATE, "clock recovery requires a committed journal")
	local staleCapture = copy(failedSnapshot)
	staleCapture.capturedAt = staleCapture.journalEntry.stagedAt - 1
	check(CustodySnapshotValidator.validate(staleCapture).code == ErrorCodes.CONFLICT, "snapshot capture cannot predate persisted evidence")
	local changedDestinationOwner = copy(failedSnapshot)
	changedDestinationOwner.journalEntry.writeSet.vehicleRecord.ownerUserId = 789
	check(not CustodySnapshotValidator.validate(changedDestinationOwner).ok, "destination owner must match the write set")

	-- The memory repository is append-only, bounded, immutable, and exact-replay safe.
	local repository = MemoryCustodySnapshotRepository.new()
	local saved = repository:save(failedSnapshot)
	check(saved.ok and repository:count() == 1, "valid snapshot must save once")
	check(table.isfrozen(saved.value) and table.isfrozen(saved.value.baselineRecovery), "saved snapshot result must be deeply frozen")
	check(repository:save(copy(failedSnapshot)).replayed, "exact snapshot save must replay")
	check(repository:count() == 1, "exact snapshot replay must not consume capacity")
	local loaded = repository:load(FAILED_TRANSFER_OPERATION)
	check(loaded.ok and table.isfrozen(loaded.value.journalEntry.writeSet), "loaded snapshot must be deeply frozen")
	local mutationAttempt = pcall(function() loaded.value.capturedAt += 1 end)
	check(not mutationAttempt, "loaded snapshot cannot be mutated by a consumer")
	local conflictingSnapshot = copy(failedSnapshot)
	conflictingSnapshot.capturedAt += 1
	check(repository:save(conflictingSnapshot).code == ErrorCodes.CONFLICT, "operation cannot replace immutable snapshot evidence")
	check(repository:load("op_bad").code == ErrorCodes.VALIDATION_FAILED, "snapshot load must validate operation IDs")
	check(repository:load(COMMITTED_TRANSFER_OPERATION).code == ErrorCodes.NOT_FOUND, "missing snapshot must fail closed")
	local boundedRepository = MemoryCustodySnapshotRepository.new({ maxSnapshots = 1 })
	check(boundedRepository:save(failedSnapshot).ok, "bounded snapshot repository must accept first entry")
	check(boundedRepository:save(pendingSnapshot).code == ErrorCodes.INVALID_STATE, "bounded snapshot repository must reject overflow")
	check(not pcall(function() MemoryCustodySnapshotRepository.new({ maxSnapshots = 0 }) end), "snapshot repository must reject zero capacity")
	check(not pcall(function() MemoryCustodySnapshotRepository.new({ maxSnapshots = CustodySnapshotConfig.MaxSnapshots + 1 }) end), "snapshot repository must reject unbounded capacity")

	-- Journal hydration preserves persisted timestamps and preflights without mutation.
	local hydratedJournal = MemoryCustodyJournalAdapter.new({ clock = function() error("hydration must not call clock") end })
	check(hydratedJournal:validateHydration(failedSnapshot.journalEntry).ok, "journal hydration preflight must accept valid entry")
	check(hydratedJournal:get(FAILED_TRANSFER_OPERATION).code == ErrorCodes.NOT_FOUND, "journal preflight must be read-only")
	local journalHydration = hydratedJournal:hydrate(failedSnapshot.journalEntry)
	check(journalHydration.ok and journalHydration.value.stagedAt == failedSnapshot.journalEntry.stagedAt, "journal hydration must preserve persisted time")
	check(hydratedJournal:hydrate(failedSnapshot.journalEntry).replayed, "exact journal hydration must replay")
	local changedJournal = copy(failedSnapshot.journalEntry)
	changedJournal.stagedAt += 1
	check(hydratedJournal:validateHydration(changedJournal).code == ErrorCodes.CONFLICT, "journal hydration cannot replace operation evidence")
	local oneEntryJournal = MemoryCustodyJournalAdapter.new({ maxEntries = 1, maxPendingEntries = 1 })
	check(oneEntryJournal:hydrate(failedSnapshot.journalEntry).ok, "bounded journal must hydrate first entry")
	check(oneEntryJournal:hydrate(pendingSnapshot.journalEntry).code == ErrorCodes.INVALID_STATE, "journal hydration must enforce total capacity")
	local onePendingJournal = MemoryCustodyJournalAdapter.new({ maxEntries = 2, maxPendingEntries = 1 })
	check(onePendingJournal:hydrate(failedSnapshot.journalEntry).ok, "pending bound fixture must hydrate")
	local secondPendingEntry = copy(failedSnapshot.journalEntry)
	secondPendingEntry.operationId = PENDING_TRANSFER_OPERATION
	secondPendingEntry.writeSet.operationId = PENDING_TRANSFER_OPERATION
	for _, event in secondPendingEntry.writeSet.events do event.operationId = PENDING_TRANSFER_OPERATION end
	check(not onePendingJournal:hydrate(secondPendingEntry).ok, "journal hydration must enforce pending capacity")
	local committedJournal = MemoryCustodyJournalAdapter.new({ clock = function() error("committed hydration must not call clock") end })
	check(committedJournal:hydrate(committedSnapshot.journalEntry).ok, "committed journal evidence must hydrate without clock access")
	check(#committedJournal:listPending().value == 0, "committed hydration must not create pending work")

	-- Ledger and transaction preflights are read-only before their explicit hydration calls.
	local preflightLedger = ProvenanceLedgerService.new()
	local ledgerPreflight = preflightLedger:validateRecoveryRegistration(recovery)
	check(ledgerPreflight.ok and ledgerPreflight.value.registeredEntityCount == #recovery.partRecords + 1, "ledger must preflight the complete baseline")
	check(preflightLedger:getHistory(ProvenanceTypes.EntityTypes.Vehicle, recovery.vehicleRecord.uid).code == ErrorCodes.NOT_FOUND, "ledger preflight must not register records")
	check(preflightLedger:registerRecovery(recovery).ok, "ledger baseline must register after preflight")
	check(preflightLedger:validateRecoveryRegistration(recovery).replayed, "registered baseline must preflight as exact replay")
	local tamperedRecovery = copy(recovery)
	tamperedRecovery.vehicleRecord.generationSeed += 1
	check(preflightLedger:validateRecoveryRegistration(tamperedRecovery).code == ErrorCodes.CONFLICT, "ledger preflight must reject immutable identity replacement")

	local preflightJournal = MemoryCustodyJournalAdapter.new()
	local preflightBoundLedger = ProvenanceLedgerService.new({ custodyJournal = preflightJournal })
	local preflightRecovery = CustodyRecoveryService.new({ custodyJournal = preflightJournal, provenanceLedger = preflightBoundLedger })
	local preflightTransfer = CustodyTransferService.new({ provenanceLedger = preflightBoundLedger, custodyRecoveryService = preflightRecovery })
	local persistedFailure = Result.err(failedSnapshot.transactionRecord.resultCode, "error.custody_snapshot.persisted_failure")
	check(preflightTransfer:usesProvenanceLedger(preflightBoundLedger), "transfer service must expose its exact ledger binding")
	check(preflightTransfer:validateTransactionHydration(failedSnapshot.transactionRecord, persistedFailure).ok, "transaction must preflight persisted failure")
	check(preflightTransfer:getTransaction(FAILED_TRANSFER_OPERATION).code == ErrorCodes.NOT_FOUND, "transaction preflight must be read-only")
	check(preflightTransfer:hydrateTransaction(failedSnapshot.transactionRecord, persistedFailure).ok, "transaction must hydrate after preflight")
	check(preflightTransfer:validateTransactionHydration(failedSnapshot.transactionRecord, persistedFailure).replayed, "hydrated transaction must preflight as replay")

	-- One bounded input restores baseline, journal, and transaction state, then reconciles exactly once.
	local targetJournal, targetLedger, targetTransfer, hydrationService = runtime(repository, 120_500)
	local hydration = hydrationService:hydrate(FAILED_TRANSFER_OPERATION)
	check(hydration.ok and hydration.hydrated, "valid snapshot must hydrate every target")
	check(hydration.value.partCount == #recovery.partRecords and hydration.value.transactionStatus == TransactionTypes.Statuses.Failed, "hydration summary must describe bounded state")
	check(targetJournal:get(FAILED_TRANSFER_OPERATION).value.status == "Pending", "hydration must restore pending journal state")
	check(targetTransfer:getTransaction(FAILED_TRANSFER_OPERATION).value.status == TransactionTypes.Statuses.Failed, "hydration must restore failed transaction state")
	check(historyCount(targetLedger, recovery, 1), "hydration must restore baseline lineage before recovery")
	check(hydrationService:hydrate(FAILED_TRANSFER_OPERATION).replayed, "exact hydration retry must replay")
	local reconciled = hydrationService:hydrateAndReconcile(FAILED_TRANSFER_OPERATION)
	check(reconciled.ok and reconciled.reconciled, "hydrated failed transaction must reconcile from journal evidence")
	check(targetJournal:get(FAILED_TRANSFER_OPERATION).value.status == "Committed", "reconciliation must acknowledge the hydrated journal")
	check(targetTransfer:getTransaction(FAILED_TRANSFER_OPERATION).value.status == TransactionTypes.Statuses.Committed, "reconciliation must commit the hydrated transaction")
	check(targetLedger:getCurrentOwner(ProvenanceTypes.EntityTypes.Vehicle, recovery.vehicleRecord.uid).value == 456, "reconciliation must restore destination ownership")
	check(historyCount(targetLedger, recovery, 2), "reconciliation must apply each lineage event once")
	check(originalFloatsMatch(reconciled.value.writeSet, recovery), "snapshot recovery must preserve every permanent float")
	local reconciliationReplay = hydrationService:hydrateAndReconcile(FAILED_TRANSFER_OPERATION)
	check(reconciliationReplay.ok and reconciliationReplay.replayed, "exact snapshot reconciliation retry must replay")
	check(historyCount(targetLedger, recovery, 2), "snapshot replay must not duplicate lineage")

	local pendingRepository = MemoryCustodySnapshotRepository.new()
	check(pendingRepository:save(pendingSnapshot).ok, "pending snapshot must save")
	local _, pendingLedger, pendingTransfer, pendingHydration = runtime(pendingRepository, 120_600)
	local pendingReconciliation = pendingHydration:hydrateAndReconcile(PENDING_TRANSFER_OPERATION)
	check(pendingReconciliation.ok and pendingReconciliation.reconciled, "pending transaction must reconcile from committed journal evidence")
	check(pendingTransfer:getTransaction(PENDING_TRANSFER_OPERATION).value.status == TransactionTypes.Statuses.Committed, "pending snapshot transaction must commit")
	check(historyCount(pendingLedger, recovery, 2), "pending snapshot must recover full lineage")

	local committedRepository = MemoryCustodySnapshotRepository.new()
	check(committedRepository:save(committedSnapshot).ok, "committed snapshot must save")
	local committedTargetJournal, committedLedger, committedTransfer, committedHydration = runtime(committedRepository, 120_700)
	local committedRecovery = committedHydration:hydrateAndReconcile(COMMITTED_TRANSFER_OPERATION)
	check(committedRecovery.ok, "committed snapshot must restore authoritative state")
	check(committedTargetJournal:get(COMMITTED_TRANSFER_OPERATION).value.status == "Committed", "committed journal must remain committed")
	check(committedTransfer:getTransaction(COMMITTED_TRANSFER_OPERATION).value.status == TransactionTypes.Statuses.Committed, "committed transaction must remain committed")
	check(historyCount(committedLedger, recovery, 2), "committed snapshot must rebuild final lineage")
	check(originalFloatsMatch(committedRecovery.value.writeSet, recovery), "committed snapshot must preserve permanent floats")

	-- Any target conflict fails during read-only preflight, before another target is mutated.
	local journalConflictRepository = MemoryCustodySnapshotRepository.new()
	check(journalConflictRepository:save(failedSnapshot).ok, "journal conflict snapshot must save")
	local conflictingTargetJournal = MemoryCustodyJournalAdapter.new()
	check(conflictingTargetJournal:hydrate(changedJournal).ok, "conflicting target journal fixture must hydrate")
	local journalConflictLedger = ProvenanceLedgerService.new({ custodyJournal = conflictingTargetJournal })
	local journalConflictRecovery = CustodyRecoveryService.new({ custodyJournal = conflictingTargetJournal, provenanceLedger = journalConflictLedger })
	local journalConflictTransfer = CustodyTransferService.new({ provenanceLedger = journalConflictLedger, custodyRecoveryService = journalConflictRecovery })
	local journalConflictHydration = CustodySnapshotHydrationService.new({
		snapshotRepository = journalConflictRepository,
		custodyJournal = conflictingTargetJournal,
		provenanceLedger = journalConflictLedger,
		custodyTransferService = journalConflictTransfer,
	})
	check(journalConflictHydration:hydrate(FAILED_TRANSFER_OPERATION).code == ErrorCodes.CONFLICT, "journal conflict must abort snapshot hydration")
	check(journalConflictLedger:getHistory(ProvenanceTypes.EntityTypes.Vehicle, recovery.vehicleRecord.uid).code == ErrorCodes.NOT_FOUND, "journal conflict must precede ledger mutation")
	check(journalConflictTransfer:getTransaction(FAILED_TRANSFER_OPERATION).code == ErrorCodes.NOT_FOUND, "journal conflict must precede transaction mutation")

	local ledgerConflictJournal = MemoryCustodyJournalAdapter.new()
	local ledgerConflictLedger = ProvenanceLedgerService.new({ custodyJournal = ledgerConflictJournal })
	check(ledgerConflictLedger:registerRecovery(tamperedRecovery).ok, "ledger conflict fixture must register altered immutable identity")
	local ledgerConflictRecovery = CustodyRecoveryService.new({ custodyJournal = ledgerConflictJournal, provenanceLedger = ledgerConflictLedger })
	local ledgerConflictTransfer = CustodyTransferService.new({ provenanceLedger = ledgerConflictLedger, custodyRecoveryService = ledgerConflictRecovery })
	local ledgerConflictHydration = CustodySnapshotHydrationService.new({
		snapshotRepository = repository,
		custodyJournal = ledgerConflictJournal,
		provenanceLedger = ledgerConflictLedger,
		custodyTransferService = ledgerConflictTransfer,
	})
	check(ledgerConflictHydration:hydrate(FAILED_TRANSFER_OPERATION).code == ErrorCodes.CONFLICT, "ledger conflict must abort snapshot hydration")
	check(ledgerConflictJournal:get(FAILED_TRANSFER_OPERATION).code == ErrorCodes.NOT_FOUND, "ledger conflict must precede journal mutation")
	check(ledgerConflictTransfer:getTransaction(FAILED_TRANSFER_OPERATION).code == ErrorCodes.NOT_FOUND, "ledger conflict must precede transaction mutation")

	local transactionConflictJournal = MemoryCustodyJournalAdapter.new()
	local transactionConflictLedger = ProvenanceLedgerService.new({ custodyJournal = transactionConflictJournal })
	local transactionConflictRecovery = CustodyRecoveryService.new({ custodyJournal = transactionConflictJournal, provenanceLedger = transactionConflictLedger })
	local transactionConflictTransfer = CustodyTransferService.new({ provenanceLedger = transactionConflictLedger, custodyRecoveryService = transactionConflictRecovery })
	local mismatchedRecord = copy(failedSnapshot.transactionRecord)
	mismatchedRecord.requestFingerprint = "different_authoritative_operation"
	check(transactionConflictTransfer:hydrateTransaction(mismatchedRecord, persistedFailure).ok, "transaction conflict fixture must hydrate")
	local transactionConflictHydration = CustodySnapshotHydrationService.new({
		snapshotRepository = repository,
		custodyJournal = transactionConflictJournal,
		provenanceLedger = transactionConflictLedger,
		custodyTransferService = transactionConflictTransfer,
	})
	check(transactionConflictHydration:hydrate(FAILED_TRANSFER_OPERATION).code == ErrorCodes.CONFLICT, "transaction conflict must abort snapshot hydration")
	check(transactionConflictJournal:get(FAILED_TRANSFER_OPERATION).code == ErrorCodes.NOT_FOUND, "transaction conflict must precede journal mutation")
	check(transactionConflictLedger:getHistory(ProvenanceTypes.EntityTypes.Vehicle, recovery.vehicleRecord.uid).code == ErrorCodes.NOT_FOUND, "transaction conflict must precede ledger mutation")

	local unrelatedJournal = MemoryCustodyJournalAdapter.new()
	local unrelatedLedger = ProvenanceLedgerService.new({ custodyJournal = unrelatedJournal })
	local bindingFailure = pcall(function()
		CustodySnapshotHydrationService.new({
			snapshotRepository = repository,
			custodyJournal = MemoryCustodyJournalAdapter.new(),
			provenanceLedger = unrelatedLedger,
			custodyTransferService = transactionConflictTransfer,
		})
	end)
	check(not bindingFailure, "snapshot hydration cannot mix unrelated journal, ledger, or transfer services")
	local missingRecoveryFailure = pcall(function()
		CustodySnapshotHydrationService.new({
			snapshotRepository = repository,
			custodyJournal = unrelatedJournal,
			provenanceLedger = unrelatedLedger,
			custodyTransferService = CustodyTransferService.new({ provenanceLedger = unrelatedLedger }),
		})
	end)
	check(not missingRecoveryFailure, "snapshot hydration requires a recovery-enabled transfer service")
	check(CustodySnapshotHydrationService.new ~= nil, "snapshot hydration service must remain server-only and constructible")

	return checks
end

return table.freeze(CustodySnapshotRepositoryTest)
