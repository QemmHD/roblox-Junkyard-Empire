--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local BuildConfig = require(Shared.Config.BuildConfig)
local CustodyJournalConfig = require(Shared.Config.CustodyJournalConfig)
local FeatureFlags = require(Shared.Config.FeatureFlags)
local ContentRegistry = require(Shared.Definitions.ContentRegistry)
local CustodyJournalTypes = require(Shared.Types.CustodyJournalTypes)
local ProvenanceTypes = require(Shared.Types.ProvenanceTypes)
local ErrorCodes = require(Shared.Util.ErrorCodes)
local Result = require(Shared.Util.Result)
local CustodyJournalValidator = require(Shared.Validation.CustodyJournalValidator)
local CustodyWriteSetValidator = require(Shared.Validation.CustodyWriteSetValidator)
local WreckPoolRegistry = require(script.Parent.Parent.Definitions.WreckPoolRegistry)
local MemoryCustodyJournalAdapter = require(script.Parent.Parent.Adapters.MemoryCustodyJournalAdapter)
local CustodyRecoveryService = require(script.Parent.Parent.Services.CustodyRecoveryService)
local CustodyTransferService = require(script.Parent.Parent.Services.CustodyTransferService)
local ProvenanceLedgerService = require(script.Parent.Parent.Services.ProvenanceLedgerService)
local RecoveryGenerationService = require(script.Parent.Parent.Services.RecoveryGenerationService)
local SalvageGuaranteeService = require(script.Parent.Parent.Services.SalvageGuaranteeService)

local CustodyJournalRecoveryTest = {}

local GENESIS_OPERATION_A = "op_40000000-0000-4000-8000-000000000001"
local TRANSFER_OPERATION_A = "op_40000000-0000-4000-8000-000000000002"
local DISCOVERY_OPERATION = "op_40000000-0000-4000-8000-000000000003"
local CAPACITY_OPERATION = "op_40000000-0000-4000-8000-000000000004"
local PENDING_OPERATION = "op_40000000-0000-4000-8000-000000000005"
local GENESIS_OPERATION_B = "op_40000000-0000-4000-8000-000000000010"
local TRANSFER_OPERATION_B = "op_40000000-0000-4000-8000-000000000011"

local function copy(value: any): any
	if type(value) ~= "table" then return value end
	local result = {}
	for key, child in value do result[copy(key)] = copy(child) end
	return result
end

local function generatedRecovery(operationId: string, firstSeed: number, timestamp: number)
	for seed = firstSeed, firstSeed + 199 do
		local generated = RecoveryGenerationService.generate(WreckPoolRegistry.byId.insurance_recovery, {
			operationId = operationId,
			playerUserId = 123,
			seed = seed,
			timestamp = timestamp,
			guaranteeState = SalvageGuaranteeService.createState(),
		}, ContentRegistry)
		if generated.ok and #generated.value.partRecords >= 3 then return generated.value end
	end
	error("journal fixture must generate at least three installed parts", 2)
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

local function allHistoriesHaveCount(ledger: any, recovery: any, expectedCount: number): boolean
	local vehicleHistory = ledger:getHistory(ProvenanceTypes.EntityTypes.Vehicle, recovery.vehicleRecord.uid)
	if not vehicleHistory.ok or #vehicleHistory.value ~= expectedCount then return false end
	for _, partRecord in recovery.partRecords do
		local partHistory = ledger:getHistory(ProvenanceTypes.EntityTypes.Part, partRecord.uid)
		if not partHistory.ok or #partHistory.value ~= expectedCount then return false end
	end
	return true
end

local function rekeyWriteSet(writeSet: any, operationId: string)
	local changed = copy(writeSet)
	changed.operationId = operationId
	for _, event in changed.events do event.operationId = operationId end
	return changed
end

local function reverseParts(writeSet: any)
	local changed = copy(writeSet)
	local count = #changed.partRecords
	for index = 1, math.floor(count / 2) do
		local opposite = count - index + 1
		changed.partRecords[index], changed.partRecords[opposite] = changed.partRecords[opposite], changed.partRecords[index]
	end
	return changed
end

local function createTransferredWriteSet(recovery: any, operationId: string)
	local ledger = ProvenanceLedgerService.new({ clock = function() return 100_100 end })
	local registered = ledger:registerRecovery(recovery)
	if not registered.ok then error("write-set source registration failed", 2) end
	local service = CustodyTransferService.new({
		provenanceLedger = ledger,
		clock = function() return 100_100 end,
	})
	local transferred = service:transferVehicleBundle(
		transferRequest(operationId, recovery.vehicleRecord.uid),
		recovery.vehicleRecord,
		recovery.partRecords
	)
	if not transferred.ok then error("write-set source transfer failed", 2) end
	return transferred.value
end

function CustodyJournalRecoveryTest.run(): number
	local checks = 0
	local function check(condition: boolean, message: string)
		if not condition then error(message, 2) end
		checks += 1
	end

	check(BuildConfig.BuildVersion == "0.4.4-custody-journal-recovery"
		or BuildConfig.BuildVersion == "0.4.5-custody-state-hydration"
		or BuildConfig.BuildVersion == "0.4.6-custody-snapshot-repository"
		or BuildConfig.BuildVersion == "0.4.7-custody-startup-recovery"
		or BuildConfig.BuildVersion == "0.4.8-custody-recovery-lease", "journal recovery build must remain on an approved descendant")
	check(BuildConfig.FeatureFlagVersion >= 8 and FeatureFlags.CustodyJournalInfrastructure, "journal recovery infrastructure must remain versioned and enabled")
	check(not FeatureFlags.RemoteEndpoints and not FeatureFlags.Persistence and not FeatureFlags.EconomyMutations, "journal slice must not enable remotes, real persistence, or economy mutation")
	check(CustodyJournalConfig.Version == 1
		and CustodyJournalConfig.MaxEntries == 256
		and CustodyJournalConfig.MaxPendingEntries == 64, "memory journal bounds must be explicit")
	check(CustodyJournalTypes.CURRENT_SCHEMA_VERSION == 1
		and CustodyJournalTypes.isStatus("Pending")
		and CustodyJournalTypes.isStatus("Committed")
		and not CustodyJournalTypes.isStatus("Failed"), "journal status contract must fail closed")
	check(table.isfrozen(CustodyJournalConfig) and table.isfrozen(CustodyJournalTypes.Statuses), "journal configuration and enums must be immutable")

	local recoveryA = generatedRecovery(GENESIS_OPERATION_A, 301, 100_000)
	local clockValue = 100_100
	local journal = MemoryCustodyJournalAdapter.new({ clock = function() return clockValue end })
	local ledger = ProvenanceLedgerService.new({
		clock = function() return clockValue end,
		custodyJournal = journal,
	})
	check(ledger:registerRecovery(recoveryA).ok, "journal-integrated ledger must register source lineage")
	local service = CustodyTransferService.new({
		provenanceLedger = ledger,
		clock = function() return clockValue end,
	})
	local transferred = service:transferVehicleBundle(
		transferRequest(TRANSFER_OPERATION_A, recoveryA.vehicleRecord.uid),
		recoveryA.vehicleRecord,
		recoveryA.partRecords
	)
	check(transferred.ok and CustodyWriteSetValidator.validate(transferred.value).ok, "authorized custody transfer must produce a valid write set")
	check(allHistoriesHaveCount(ledger, recoveryA, 2), "journaled transfer must commit the entire ledger bundle")
	local journalEntry = journal:get(TRANSFER_OPERATION_A)
	check(journalEntry.ok and CustodyJournalValidator.validate(journalEntry.value).ok, "committed journal entry must validate")
	check(journalEntry.value.status == CustodyJournalTypes.Statuses.Committed
		and journalEntry.value.committedAt == clockValue, "successful transfer must acknowledge its staged journal entry")
	check(journalEntry.value.writeSet.events[1].eventId == transferred.value.events[1].eventId, "journal must preserve exact committed event identities")
	check(#journal:listPending().value == 0, "successful transfer must leave no pending recovery")
	check(table.isfrozen(journalEntry.value)
		and table.isfrozen(journalEntry.value.writeSet)
		and table.isfrozen(journalEntry.value.writeSet.events), "journal reads must be recursively immutable")
	local mutateJournalRead = pcall(function() journalEntry.value.status = "Pending" end)
	check(not mutateJournalRead, "callers must not mutate journal snapshots")
	local transferReplay = service:transferVehicleBundle(
		transferRequest(TRANSFER_OPERATION_A, recoveryA.vehicleRecord.uid),
		recoveryA.vehicleRecord,
		recoveryA.partRecords
	)
	check(transferReplay.ok and transferReplay.replayed, "exact transaction retry must replay")
	check(allHistoriesHaveCount(ledger, recoveryA, 2), "transaction replay must not duplicate lineage")

	-- The adapter stages before commit, authenticates acknowledgements, and rejects changed operation reuse.
	local pendingJournal = MemoryCustodyJournalAdapter.new({ clock = function() return 100_110 end })
	local staged = pendingJournal:stage(transferred.value)
	check(staged.ok and staged.value.status == CustodyJournalTypes.Statuses.Pending, "valid write set must stage as pending")
	check(staged.value.stagedAt >= staged.value.writeSet.preparedAt and staged.value.committedAt == nil, "pending entry timestamps must be monotonic")
	local stageReplay = pendingJournal:stage(transferred.value)
	check(stageReplay.ok and stageReplay.replayed, "exact stage retry must be idempotent")
	local reordered = reverseParts(transferred.value)
	check(CustodyWriteSetValidator.validate(reordered).ok, "reordered fixture must remain structurally valid")
	check(pendingJournal:stage(reordered).code == ErrorCodes.CONFLICT, "changed payload cannot reuse a staged operation")
	check(pendingJournal:markCommitted(TRANSFER_OPERATION_A, nil).code == ErrorCodes.VALIDATION_FAILED, "commit acknowledgement requires the exact write set")
	check(pendingJournal:markCommitted(TRANSFER_OPERATION_A, reordered).code == ErrorCodes.CONFLICT, "commit acknowledgement must authenticate the exact staged write set")
	check(pendingJournal:get(TRANSFER_OPERATION_A).value.status == CustodyJournalTypes.Statuses.Pending, "rejected acknowledgement must preserve pending state")
	local acknowledged = pendingJournal:markCommitted(TRANSFER_OPERATION_A, transferred.value)
	check(acknowledged.ok and acknowledged.value.status == CustodyJournalTypes.Statuses.Committed, "exact write set must acknowledge commit")
	local acknowledgementReplay = pendingJournal:markCommitted(TRANSFER_OPERATION_A, transferred.value)
	check(acknowledgementReplay.ok and acknowledgementReplay.replayed, "commit acknowledgement must be idempotent")
	check(#pendingJournal:listPending().value == 0, "acknowledged entries must leave the pending index")

	local unknownField = copy(staged.value)
	unknownField.clientPrice = 1
	check(not CustodyJournalValidator.validate(unknownField).ok, "journal entry must reject unknown client-like fields")
	local falsePending = copy(acknowledged.value)
	falsePending.status = CustodyJournalTypes.Statuses.Pending
	check(CustodyJournalValidator.validate(falsePending).code == ErrorCodes.INVALID_STATE, "pending entry cannot carry a commit timestamp")
	local earlyStage = copy(staged.value)
	earlyStage.stagedAt = earlyStage.writeSet.preparedAt - 1
	check(not CustodyJournalValidator.validate(earlyStage).ok, "journal stage cannot predate write-set preparation")
	local duplicateEvent = copy(transferred.value)
	duplicateEvent.events[2].eventId = duplicateEvent.events[1].eventId
	check(not CustodyWriteSetValidator.validate(duplicateEvent).ok, "write set must reject duplicate event identities globally")

	-- An unapplied pending entry rehydrates the complete bundle, then replays without duplication.
	local recoveryJournal = MemoryCustodyJournalAdapter.new({ clock = function() return 100_120 end })
	check(recoveryJournal:stage(transferred.value).ok, "pending recovery fixture must stage")
	local recoveryLedger = ProvenanceLedgerService.new({ custodyJournal = recoveryJournal })
	check(recoveryLedger:registerRecovery(recoveryA).ok, "recovery ledger must register pre-transfer lineage")
	local recoveryService = CustodyRecoveryService.new({
		custodyJournal = recoveryJournal,
		provenanceLedger = recoveryLedger,
	})
	local recovered = recoveryService:recover(TRANSFER_OPERATION_A)
	check(recovered.ok and not recovered.value.ledgerReplayed and not recovered.value.journalReplayed, "pending unapplied write set must apply and acknowledge")
	check(allHistoriesHaveCount(recoveryLedger, recoveryA, 2), "recovery must append every custody event atomically")
	check(recoveryLedger:getCurrentOwner("Vehicle", recoveryA.vehicleRecord.uid).value == 456, "recovery must advance authoritative vehicle owner")
	for _, partRecord in recovered.value.writeSet.partRecords do
		local originalPart = nil
		for _, candidate in recoveryA.partRecords do
			if candidate.uid == partRecord.uid then originalPart = candidate break end
		end
		check(originalPart ~= nil and partRecord.originalFloat == originalPart.originalFloat, "recovery must preserve exact permanent part float")
	end
	local recoveredReplay = recoveryService:recover(TRANSFER_OPERATION_A)
	check(recoveredReplay.ok and recoveredReplay.replayed
		and recoveredReplay.value.ledgerReplayed
		and recoveredReplay.value.journalReplayed, "committed recovery retry must report complete replay")
	check(allHistoriesHaveCount(recoveryLedger, recoveryA, 2), "recovery replay must not duplicate events")

	-- A committed durable entry can hydrate a fresh ledger after process-memory loss.
	local committedJournal = MemoryCustodyJournalAdapter.new({ clock = function() return 100_130 end })
	check(committedJournal:stage(transferred.value).ok, "committed hydration fixture must stage")
	check(committedJournal:markCommitted(TRANSFER_OPERATION_A, transferred.value).ok, "committed hydration fixture must acknowledge")
	local hydratedLedger = ProvenanceLedgerService.new({ custodyJournal = committedJournal })
	check(hydratedLedger:registerRecovery(recoveryA).ok, "hydration ledger must register baseline lineage")
	local hydrated = CustodyRecoveryService.new({
		custodyJournal = committedJournal,
		provenanceLedger = hydratedLedger,
	}):recover(TRANSFER_OPERATION_A)
	check(hydrated.ok and not hydrated.value.ledgerReplayed and hydrated.value.journalReplayed, "committed journal must hydrate missing memory state")
	check(allHistoriesHaveCount(hydratedLedger, recoveryA, 2), "committed hydration must restore the complete bundle")

	-- If commit acknowledgement fails after ledger commit, recovery reconciles the pending entry safely.
	local failureJournal = MemoryCustodyJournalAdapter.new({ clock = function() return 100_140 end })
	local failAcknowledgement = true
	local journalProxy = {}
	function journalProxy:stage(writeSet: any) return failureJournal:stage(writeSet) end
	function journalProxy:get(operationId: string) return failureJournal:get(operationId) end
	function journalProxy:listPending() return failureJournal:listPending() end
	function journalProxy:markCommitted(operationId: string, expectedWriteSet: any?)
		if failAcknowledgement then
			failAcknowledgement = false
			return Result.err(ErrorCodes.PERSISTENCE_UNAVAILABLE, "error.test.commit_acknowledgement")
		end
		return failureJournal:markCommitted(operationId, expectedWriteSet)
	end
	local failureLedger = ProvenanceLedgerService.new({
		clock = function() return 100_140 end,
		custodyJournal = journalProxy,
	})
	check(failureLedger:registerRecovery(recoveryA).ok, "acknowledgement failure ledger must register")
	local failureService = CustodyTransferService.new({
		provenanceLedger = failureLedger,
		clock = function() return 100_140 end,
	})
	local failedTransfer = failureService:transferVehicleBundle(
		transferRequest(TRANSFER_OPERATION_A, recoveryA.vehicleRecord.uid),
		recoveryA.vehicleRecord,
		recoveryA.partRecords
	)
	check(failedTransfer.code == ErrorCodes.PERSISTENCE_UNAVAILABLE, "failed commit acknowledgement must surface explicitly")
	check(allHistoriesHaveCount(failureLedger, recoveryA, 2), "acknowledgement failure must not roll back an already committed atomic ledger")
	check(failureJournal:get(TRANSFER_OPERATION_A).value.status == CustodyJournalTypes.Statuses.Pending, "unacknowledged commit must remain recoverable")
	local reconciled = CustodyRecoveryService.new({
		custodyJournal = journalProxy,
		provenanceLedger = failureLedger,
	}):recover(TRANSFER_OPERATION_A)
	check(reconciled.ok and reconciled.value.ledgerReplayed, "recovery must recognize the already-applied ledger bundle")
	check(failureJournal:get(TRANSFER_OPERATION_A).value.status == CustodyJournalTypes.Statuses.Committed, "recovery must finish the missing acknowledgement")
	check(allHistoriesHaveCount(failureLedger, recoveryA, 2), "acknowledgement recovery must remain exactly-once")

	-- Batch recovery isolates one conflicted entry and continues with an independent valid bundle.
	local recoveryB = generatedRecovery(GENESIS_OPERATION_B, 701, 100_010)
	local writeSetB = createTransferredWriteSet(recoveryB, TRANSFER_OPERATION_B)
	local batchJournal = MemoryCustodyJournalAdapter.new({ clock = function() return 100_150 end })
	check(batchJournal:stage(transferred.value).ok and batchJournal:stage(writeSetB).ok, "batch fixtures must stage independently")
	local batchLedger = ProvenanceLedgerService.new({
		clock = function() return 100_150 end,
		custodyJournal = batchJournal,
	})
	check(batchLedger:registerRecovery(recoveryA).ok and batchLedger:registerRecovery(recoveryB).ok, "batch ledger must register independent recoveries")
	local advancedPart = batchLedger:append(recoveryA.partRecords[1], {
		operationId = DISCOVERY_OPERATION,
		eventDefinitionId = ProvenanceTypes.EventDefinitionIds.Discovered,
		actorUserId = 123,
		expectedOwnerUserId = 123,
		discoveryDefinitionId = "inspection_walkaround",
	})
	check(advancedPart.ok, "conflict fixture must advance one part independently")
	local batchResult = CustodyRecoveryService.new({
		custodyJournal = batchJournal,
		provenanceLedger = batchLedger,
	}):recoverPending()
	check(batchResult.ok
		and batchResult.value.attemptedCount == 2
		and batchResult.value.recoveredCount == 1
		and batchResult.value.failureCount == 1, "batch recovery must report success and conflict without starvation")
	check(table.isfrozen(batchResult.value) and table.isfrozen(batchResult.value.outcomes), "batch recovery summary must be immutable")
	check(batchJournal:get(TRANSFER_OPERATION_A).value.status == CustodyJournalTypes.Statuses.Pending, "conflicted entry must remain pending for intervention")
	check(batchJournal:get(TRANSFER_OPERATION_B).value.status == CustodyJournalTypes.Statuses.Committed, "independent valid entry must still recover")
	check(batchLedger:getCurrentOwner("Vehicle", recoveryA.vehicleRecord.uid).value == 123, "conflicted bundle must not partially transfer its vehicle")
	check(batchLedger:getCurrentOwner("Vehicle", recoveryB.vehicleRecord.uid).value == 456, "independent bundle must transfer during batch recovery")
	check(#batchLedger:getHistory("Vehicle", recoveryA.vehicleRecord.uid).value == 1, "conflicted bundle must leave untouched entity histories unchanged")

	-- Capacity limits are bounded and released only when pending work is acknowledged.
	local capacityJournal = MemoryCustodyJournalAdapter.new({
		clock = function() return 100_160 end,
		maxEntries = 1,
		maxPendingEntries = 1,
	})
	check(capacityJournal:stage(transferred.value).ok, "bounded journal must accept its first entry")
	local capacityWriteSet = rekeyWriteSet(transferred.value, CAPACITY_OPERATION)
	check(CustodyWriteSetValidator.validate(capacityWriteSet).ok, "rekeyed capacity fixture must validate")
	check(capacityJournal:stage(capacityWriteSet).code == ErrorCodes.INVALID_STATE, "entry capacity must reject overflow")
	local pendingLimitJournal = MemoryCustodyJournalAdapter.new({
		clock = function() return 100_170 end,
		maxEntries = 2,
		maxPendingEntries = 1,
	})
	check(pendingLimitJournal:stage(transferred.value).ok, "pending-limit journal must stage first entry")
	local pendingWriteSet = rekeyWriteSet(transferred.value, PENDING_OPERATION)
	check(pendingLimitJournal:stage(pendingWriteSet).code == ErrorCodes.INVALID_STATE, "pending limit must reject concurrent overflow")
	check(pendingLimitJournal:markCommitted(TRANSFER_OPERATION_A, transferred.value).ok, "acknowledgement must release pending capacity")
	check(pendingLimitJournal:stage(pendingWriteSet).ok, "released pending capacity must accept later work")
	local oversizedPendingLimit = pcall(function()
		MemoryCustodyJournalAdapter.new({
			maxEntries = CustodyJournalConfig.MaxEntries,
			maxPendingEntries = CustodyJournalConfig.MaxPendingEntries + 1,
		})
	end)
	check(not oversizedPendingLimit, "adapter cannot exceed configured pending capacity")
	local reducedEntryJournal = MemoryCustodyJournalAdapter.new({ maxEntries = 1 })
	check(reducedEntryJournal:stage(transferred.value).ok, "reduced entry capacity must safely derive its pending limit")

	local noJournalLedger = ProvenanceLedgerService.new()
	check(noJournalLedger:applyCustodyWriteSet(transferred.value).code == ErrorCodes.PERSISTENCE_UNAVAILABLE, "untrusted write set cannot bypass journal authentication")
	check(recoveryService:recover("not-an-operation").code == ErrorCodes.VALIDATION_FAILED, "malformed recovery operation must fail closed")
	check(recoveryService:recover("op_40000000-0000-4000-8000-000000000099").code == ErrorCodes.NOT_FOUND, "unknown recovery operation must not fabricate state")
	return checks
end

return table.freeze(CustodyJournalRecoveryTest)
