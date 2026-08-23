--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local BuildConfig = require(Shared.Config.BuildConfig)
local FeatureFlags = require(Shared.Config.FeatureFlags)
local CustodyConfig = require(Shared.Config.CustodyConfig)
local ContentRegistry = require(Shared.Definitions.ContentRegistry)
local ProvenanceTypes = require(Shared.Types.ProvenanceTypes)
local TransactionTypes = require(Shared.Types.TransactionTypes)
local CustodyWriteSetTypes = require(Shared.Types.CustodyWriteSetTypes)
local ErrorCodes = require(Shared.Util.ErrorCodes)
local CustodyWriteSetValidator = require(Shared.Validation.CustodyWriteSetValidator)
local WreckPoolRegistry = require(script.Parent.Parent.Definitions.WreckPoolRegistry)
local CustodyTransferService = require(script.Parent.Parent.Services.CustodyTransferService)
local ProvenanceLedgerService = require(script.Parent.Parent.Services.ProvenanceLedgerService)
local RecoveryGenerationService = require(script.Parent.Parent.Services.RecoveryGenerationService)
local SalvageGuaranteeService = require(script.Parent.Parent.Services.SalvageGuaranteeService)

local AtomicCustodyFoundationTest = {}

local GENESIS_OPERATION = "op_30000000-0000-4000-8000-000000000001"
local TRANSFER_OPERATION = "op_30000000-0000-4000-8000-000000000002"
local MISSING_OPERATION = "op_30000000-0000-4000-8000-000000000003"
local UNAUTHORIZED_OPERATION = "op_30000000-0000-4000-8000-000000000004"
local MALFORMED_OPERATION = "op_30000000-0000-4000-8000-000000000005"
local SINK_OPERATION = "op_30000000-0000-4000-8000-000000000006"
local COLLISION_OPERATION = "op_30000000-0000-4000-8000-000000000007"
local CAPACITY_OPERATION = "op_30000000-0000-4000-8000-000000000008"
local LEGACY_SINK_OPERATION = "op_30000000-0000-4000-8000-000000000009"
local TAMPER_OPERATION = "op_30000000-0000-4000-8000-000000000010"
local BATCH_SINK_OPERATION = "op_30000000-0000-4000-8000-000000000011"
local LOCK_OPERATION = "op_30000000-0000-4000-8000-000000000012"
local STATE_OPERATION = "op_30000000-0000-4000-8000-000000000013"
local COLLISION_EVENT_ID = "history_30000000-0000-4000-8000-000000000099"

local function copy(value: any): any
	if type(value) ~= "table" then return value end
	local result = {}
	for key, child in value do result[copy(key)] = copy(child) end
	return result
end

local function generatedRecovery()
	for seed = 101, 300 do
		local generated = RecoveryGenerationService.generate(WreckPoolRegistry.byId.insurance_recovery, {
			operationId = GENESIS_OPERATION,
			playerUserId = 123,
			seed = seed,
			timestamp = 90_000,
			guaranteeState = SalvageGuaranteeService.createState(),
		}, ContentRegistry)
		if generated.ok and #generated.value.partRecords >= 3 then return generated.value end
	end
	error("custody fixture must generate at least three installed parts", 2)
end

local function request(operationId: string, actorUserId: number?, expectedOwnerUserId: number?, newOwnerUserId: number?)
	return {
		operationId = operationId,
		actorUserId = actorUserId or 123,
		vehicleId = "",
		expectedOwnerUserId = expectedOwnerUserId or 123,
		newOwnerUserId = newOwnerUserId or 456,
	}
end

local function createHarness(recovery: any, ledgerOptions: any?, transactionRecords: {any}?)
	local ledger = ProvenanceLedgerService.new(ledgerOptions)
	local registered = ledger:registerRecovery(recovery)
	if not registered.ok then error("fixture lineage registration failed", 2) end
	local service = CustodyTransferService.new({
		provenanceLedger = ledger,
		clock = function() return 90_100 end,
		onTransactionRecord = if transactionRecords then function(record)
			table.insert(transactionRecords, copy(record))
		end else nil,
	})
	return ledger, service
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

function AtomicCustodyFoundationTest.run(): number
	local checks = 0
	local function check(condition: boolean, message: string)
		if not condition then error(message, 2) end
		checks += 1
	end

	check(BuildConfig.BuildVersion == "0.4.3-atomic-custody-foundation"
		or BuildConfig.BuildVersion == "0.4.4-custody-journal-recovery"
		or BuildConfig.BuildVersion == "0.4.5-custody-state-hydration"
		or BuildConfig.BuildVersion == "0.4.6-custody-snapshot-repository"
		or BuildConfig.BuildVersion == "0.4.7-custody-startup-recovery"
		or BuildConfig.BuildVersion == "0.4.8-custody-recovery-lease", "atomic custody build must remain on an approved descendant")
	check(BuildConfig.FeatureFlagVersion >= 7 and FeatureFlags.AtomicCustodyInfrastructure, "atomic custody infrastructure must remain versioned and enabled")
	check(not FeatureFlags.RemoteEndpoints and not FeatureFlags.Persistence and not FeatureFlags.EconomyMutations, "custody runtime, persistence, and economy must remain disabled")
	check(CustodyConfig.Version == 1 and CustodyConfig.TransferableVehicleStates.InTransit, "custody states must be explicit configuration")
	check(not CustodyConfig.TransferableVehicleStates.Scrapped and not CustodyConfig.TransferableVehicleStates.InBay, "terminal and active-work states must not transfer")
	check(CustodyWriteSetTypes.CURRENT_SCHEMA_VERSION == 1, "custody write set must be schema-versioned")
	local recovery = generatedRecovery()
	local transactionRecords = {}
	local ledger, service = createHarness(recovery, nil, transactionRecords)
	local transferRequest = request(TRANSFER_OPERATION)
	transferRequest.vehicleId = recovery.vehicleRecord.uid
	local lockedVehicle = copy(recovery.vehicleRecord)
	lockedVehicle.lockedByOperationId = TRANSFER_OPERATION
	local lockedParts = copy(recovery.partRecords)
	for _, partRecord in lockedParts do partRecord.lockedByOperationId = TRANSFER_OPERATION end
	local transferred = service:transferVehicleBundle(transferRequest, lockedVehicle, lockedParts)
	check(transferred.ok, "complete owner-authorized custody bundle must transfer")
	check(transferred.value.vehicleRecord.ownerUserId == 456, "vehicle owner must transfer")
	check(transferred.value.vehicleRecord.marketData.previousOwnerCount == 1, "vehicle custody count must increment once")
	check(transferred.value.vehicleRecord.lockedByOperationId == nil, "successful custody settlement must release matching vehicle lock")
	check(#transferred.value.partRecords == #recovery.partRecords, "every installed part must return in the committed bundle")
	check(#transferred.value.events == #recovery.partRecords + 1, "every entity must receive one custody event")
	check(CustodyWriteSetValidator.validate(transferred.value).ok, "committed custody write set must validate")
	check(allHistoriesHaveCount(ledger, recovery, 2), "all vehicle and part ledgers must commit together")
	check(ledger:getCurrentOwner("Vehicle", recovery.vehicleRecord.uid).value == 456, "ledger vehicle owner must advance")

	local originalPartsById = {}
	for _, partRecord in recovery.partRecords do originalPartsById[partRecord.uid] = partRecord end
	for _, partRecord in transferred.value.partRecords do
		local original = originalPartsById[partRecord.uid]
		check(original ~= nil, "transferred part must belong to original bundle")
		check(partRecord.location.ownerUserId == 456 and partRecord.location.state == "Installed", "installed part custody must transfer without detaching")
		check(partRecord.location.vehicleId == transferred.value.vehicleRecord.uid, "part must remain installed in transferred vehicle")
		check(partRecord.originalFloat == original.originalFloat, "custody transfer must preserve exact permanent float")
		check(partRecord.wearSeed == original.wearSeed and partRecord.wearPatternSeed == original.wearPatternSeed, "custody transfer must preserve wear identity")
		check(partRecord.matchingNumbers == original.matchingNumbers and partRecord.originalVehicleId == original.originalVehicleId, "custody transfer must preserve matching-number identity")
		check(partRecord.marketData.previousOwnerCount == 1, "part custody count must increment once")
		check(partRecord.lockedByOperationId == nil, "successful custody settlement must release matching part lock")
		check(ledger:getCurrentOwner("Part", partRecord.uid).value == 456, "part ledger owner must advance")
	end
	for _, event in transferred.value.events do
		check(event.eventDefinitionId == ProvenanceTypes.EventDefinitionIds.OwnershipTransferred, "bundle event must be a custody transfer")
		check(event.operationId == TRANSFER_OPERATION and event.sequence == 2, "bundle event must share operation and advance one sequence")
		check(event.ownerUserIdBefore == 123 and event.ownerUserIdAfter == 456, "bundle event must preserve custody transition")
	end
	check(table.isfrozen(transferred.value) and table.isfrozen(transferred.value.partRecords), "committed custody result must be recursively frozen")
	local injectedWriteSet = copy(transferred.value)
	injectedWriteSet.clientPrice = 1
	check(not CustodyWriteSetValidator.validate(injectedWriteSet).ok, "write set must reject unknown economic fields")
	local detachedWriteSet = copy(transferred.value)
	detachedWriteSet.vehicleRecord.provenance.historyEventIds[#detachedWriteSet.vehicleRecord.provenance.historyEventIds] = COLLISION_EVENT_ID
	check(not CustodyWriteSetValidator.validate(detachedWriteSet).ok, "write set must reject detached vehicle event reference")
	local wrongOwnerWriteSet = copy(transferred.value)
	wrongOwnerWriteSet.partRecords[1].location.ownerUserId = 789
	check(not CustodyWriteSetValidator.validate(wrongOwnerWriteSet).ok, "write set must reject inconsistent part destination owner")
	local missingWriteSetPart = copy(transferred.value)
	table.remove(missingWriteSetPart.partRecords)
	check(not CustodyWriteSetValidator.validate(missingWriteSetPart).ok, "write set must reject missing part projection")
	local transaction = service:getTransaction(TRANSFER_OPERATION)
	check(transaction.ok and transaction.value.status == TransactionTypes.Statuses.Committed, "custody transaction must commit through transaction boundary")
	check(transaction.value.relatedVehicleId == recovery.vehicleRecord.uid, "transaction audit must link the vehicle")
	check(#transactionRecords == 2 and transactionRecords[1].status == "Pending" and transactionRecords[2].status == "Committed", "transaction sink must observe pending then committed")

	local replay = service:transferVehicleBundle(transferRequest, lockedVehicle, lockedParts)
	check(replay.ok and replay.replayed, "exact stale custody retry must return cached transaction outcome")
	check(replay.value.events[1].eventId == transferred.value.events[1].eventId, "custody replay must preserve original event identities")
	check(allHistoriesHaveCount(ledger, recovery, 2), "custody replay must not duplicate any event")
	local changedTarget = copy(transferRequest)
	changedTarget.newOwnerUserId = 789
	check(service:transferVehicleBundle(changedTarget, lockedVehicle, lockedParts).code == ErrorCodes.CONFLICT, "operation reuse with changed target owner must fail")
	local changedBundle = copy(recovery.partRecords)
	table.remove(changedBundle)
	check(service:transferVehicleBundle(transferRequest, lockedVehicle, changedBundle).code == ErrorCodes.CONFLICT, "operation reuse with a changed part set must fail at transaction boundary")

	-- Bundle validation rejects incomplete, duplicated, unrelated, and client-shaped requests before mutation.
	local missingLedger, missingService = createHarness(recovery)
	local missingRequest = request(MISSING_OPERATION)
	missingRequest.vehicleId = recovery.vehicleRecord.uid
	local missingParts = copy(recovery.partRecords)
	table.remove(missingParts)
	check(missingService:transferVehicleBundle(missingRequest, recovery.vehicleRecord, missingParts).code == ErrorCodes.CONFLICT, "missing installed part must reject bundle")
	check(allHistoriesHaveCount(missingLedger, recovery, 1), "incomplete bundle rejection must be atomic")
	local duplicateParts = copy(recovery.partRecords)
	table.insert(duplicateParts, duplicateParts[1])
	local duplicateRequest = request(MALFORMED_OPERATION)
	duplicateRequest.vehicleId = recovery.vehicleRecord.uid
	check(missingService:transferVehicleBundle(duplicateRequest, recovery.vehicleRecord, duplicateParts).code == ErrorCodes.VALIDATION_FAILED, "duplicate part IDs must fail request validation")
	local injectedRequest = copy(duplicateRequest)
	injectedRequest.clientPrice = 1
	check(missingService:transferVehicleBundle(injectedRequest, recovery.vehicleRecord, recovery.partRecords).code == ErrorCodes.VALIDATION_FAILED, "unknown client-like fields must fail")
	local wrongVehicleRequest = request(MALFORMED_OPERATION)
	wrongVehicleRequest.vehicleId = "veh_30000000-0000-4000-8000-000000000099"
	check(missingService:transferVehicleBundle(wrongVehicleRequest, recovery.vehicleRecord, recovery.partRecords).code == ErrorCodes.VALIDATION_FAILED, "request and authoritative vehicle identity must match")
	local sameOwnerRequest = request(MALFORMED_OPERATION, 123, 123, 123)
	sameOwnerRequest.vehicleId = recovery.vehicleRecord.uid
	check(missingService:transferVehicleBundle(sameOwnerRequest, recovery.vehicleRecord, recovery.partRecords).code == ErrorCodes.VALIDATION_FAILED, "same-owner transfer must fail")
	local unrelatedPart = copy(recovery.partRecords)
	unrelatedPart[1].location.vehicleId = "veh_30000000-0000-4000-8000-000000000098"
	check(missingService:transferVehicleBundle(duplicateRequest, recovery.vehicleRecord, unrelatedPart).code == ErrorCodes.CONFLICT, "part linked to another vehicle must fail bundle validation")
	local tamperedParts = copy(recovery.partRecords)
	local tamperedPart = tamperedParts[1]
	local tamperedDefinition = ContentRegistry.parts[tamperedPart.definitionId]
	tamperedPart.originalFloat = if tamperedPart.originalFloat > tamperedDefinition.minFloat
		then (tamperedPart.originalFloat + tamperedDefinition.minFloat) / 2
		else (tamperedPart.originalFloat + tamperedDefinition.maxFloat) / 2
	local tamperRequest = request(TAMPER_OPERATION)
	tamperRequest.vehicleId = recovery.vehicleRecord.uid
	check(missingService:transferVehicleBundle(tamperRequest, recovery.vehicleRecord, tamperedParts).code == ErrorCodes.CONFLICT, "registered permanent part identity cannot be substituted")
	local otherLockedVehicle = copy(recovery.vehicleRecord)
	otherLockedVehicle.lockedByOperationId = TRANSFER_OPERATION
	local lockRequest = request(LOCK_OPERATION)
	lockRequest.vehicleId = recovery.vehicleRecord.uid
	check(missingService:transferVehicleBundle(lockRequest, otherLockedVehicle, recovery.partRecords).code == ErrorCodes.CONFLICT, "another operation's vehicle lock must block custody")
	local terminalVehicle = copy(recovery.vehicleRecord)
	terminalVehicle.state = "Scrapped"
	local stateRequest = request(STATE_OPERATION)
	stateRequest.vehicleId = recovery.vehicleRecord.uid
	check(missingService:transferVehicleBundle(stateRequest, terminalVehicle, recovery.partRecords).code == ErrorCodes.INVALID_STATE, "terminal vehicle state must block custody")
	check(allHistoriesHaveCount(missingLedger, recovery, 1), "all malformed bundle cases must leave lineage untouched")

	local unauthorizedLedger, unauthorizedService = createHarness(recovery)
	local unauthorizedRequest = request(UNAUTHORIZED_OPERATION, 789, 789, 456)
	unauthorizedRequest.vehicleId = recovery.vehicleRecord.uid
	check(unauthorizedService:transferVehicleBundle(unauthorizedRequest, recovery.vehicleRecord, recovery.partRecords).code == ErrorCodes.UNAUTHORIZED, "non-owner actor must fail transaction authorization")
	check(allHistoriesHaveCount(unauthorizedLedger, recovery, 1), "unauthorized custody attempt must not append")
	check(unauthorizedService:getTransaction(UNAUTHORIZED_OPERATION).value.status == TransactionTypes.Statuses.Rejected, "unauthorized custody transaction must be auditable")

	-- A batch sink observes the complete frozen write set before any in-memory commit.
	local batchLedger: any = nil
	local batchSinkCalls = 0
	local batchSinkSawPreCommit = false
	local batchSinkSawFrozen = false
	batchLedger = ProvenanceLedgerService.new({
		clock = function() return 90_100 end,
		onAppendBatch = function(writeSet)
			batchSinkCalls += 1
			batchSinkSawPreCommit = allHistoriesHaveCount(batchLedger, recovery, 1)
			batchSinkSawFrozen = table.isfrozen(writeSet)
				and table.isfrozen(writeSet.events)
				and table.isfrozen(writeSet.partRecords)
				and CustodyWriteSetValidator.validate(writeSet).ok
			return true
		end,
	})
	check(batchLedger:registerRecovery(recovery).ok, "batch sink fixture must register")
	local batchService = CustodyTransferService.new({ provenanceLedger = batchLedger, clock = function() return 90_100 end })
	local batchSinkRequest = request(BATCH_SINK_OPERATION)
	batchSinkRequest.vehicleId = recovery.vehicleRecord.uid
	check(batchService:transferVehicleBundle(batchSinkRequest, recovery.vehicleRecord, recovery.partRecords).ok, "accepted batch sink must allow commit")
	check(batchSinkCalls == 1 and batchSinkSawPreCommit and batchSinkSawFrozen, "batch sink must receive one frozen pre-commit write set")
	check(allHistoriesHaveCount(batchLedger, recovery, 2), "accepted batch sink must commit every entity afterward")

	-- Batch sink, legacy single-event sink, capacity, and ID collision failures are atomic.
	local sinkLedger, sinkService = createHarness(recovery, {
		clock = function() return 90_100 end,
		onAppendBatch = function() error("simulated atomic sink outage") end,
	})
	local sinkRequest = request(SINK_OPERATION)
	sinkRequest.vehicleId = recovery.vehicleRecord.uid
	check(sinkService:transferVehicleBundle(sinkRequest, recovery.vehicleRecord, recovery.partRecords).code == ErrorCodes.PERSISTENCE_UNAVAILABLE, "batch sink outage must fail transaction")
	check(allHistoriesHaveCount(sinkLedger, recovery, 1), "batch sink outage must leave all histories unchanged")
	check(sinkService:getTransaction(SINK_OPERATION).value.status == TransactionTypes.Statuses.Failed, "sink outage transaction must be marked failed")

	local legacySinkLedger, legacySinkService = createHarness(recovery, {
		onAppend = function() return true end,
	})
	local legacySinkRequest = request(LEGACY_SINK_OPERATION)
	legacySinkRequest.vehicleId = recovery.vehicleRecord.uid
	check(legacySinkService:transferVehicleBundle(legacySinkRequest, recovery.vehicleRecord, recovery.partRecords).code == ErrorCodes.PERSISTENCE_UNAVAILABLE, "single-event sink cannot claim atomic batch durability")
	check(allHistoriesHaveCount(legacySinkLedger, recovery, 1), "legacy sink rejection must leave all histories unchanged")

	local collisionLedger, collisionService = createHarness(recovery, {
		clock = function() return 90_100 end,
		eventIdFactory = function() return COLLISION_EVENT_ID end,
	})
	local collisionRequest = request(COLLISION_OPERATION)
	collisionRequest.vehicleId = recovery.vehicleRecord.uid
	check(collisionService:transferVehicleBundle(collisionRequest, recovery.vehicleRecord, recovery.partRecords).code == ErrorCodes.CONFLICT, "within-bundle event ID collision must fail")
	check(allHistoriesHaveCount(collisionLedger, recovery, 1), "within-bundle event collision must be atomic")

	local capacityLedger, capacityService = createHarness(recovery, { maxEventsPerEntity = 1 })
	local capacityRequest = request(CAPACITY_OPERATION)
	capacityRequest.vehicleId = recovery.vehicleRecord.uid
	check(capacityService:transferVehicleBundle(capacityRequest, recovery.vehicleRecord, recovery.partRecords).code == ErrorCodes.INVALID_STATE, "history capacity must reject entire bundle")
	check(allHistoriesHaveCount(capacityLedger, recovery, 1), "capacity rejection must leave every history unchanged")

	return checks
end

return table.freeze(AtomicCustodyFoundationTest)
