--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local BuildConfig = require(Shared.Config.BuildConfig)
local CustodyRecoveryPlannerConfig = require(Shared.Config.CustodyRecoveryPlannerConfig)
local FeatureFlags = require(Shared.Config.FeatureFlags)
local ContentRegistry = require(Shared.Definitions.ContentRegistry)
local CustodyRecoveryPlannerTypes = require(Shared.Types.CustodyRecoveryPlannerTypes)
local CustodySnapshotTypes = require(Shared.Types.CustodySnapshotTypes)
local ProvenanceTypes = require(Shared.Types.ProvenanceTypes)
local ErrorCodes = require(Shared.Util.ErrorCodes)
local Result = require(Shared.Util.Result)
local CustodyRecoveryPlannerValidator = require(Shared.Validation.CustodyRecoveryPlannerValidator)
local MemoryCustodyJournalAdapter = require(script.Parent.Parent.Adapters.MemoryCustodyJournalAdapter)
local MemoryCustodySnapshotRepository = require(script.Parent.Parent.Adapters.MemoryCustodySnapshotRepository)
local WreckPoolRegistry = require(script.Parent.Parent.Definitions.WreckPoolRegistry)
local CustodyRecoveryService = require(script.Parent.Parent.Services.CustodyRecoveryService)
local CustodySnapshotHydrationService = require(script.Parent.Parent.Services.CustodySnapshotHydrationService)
local CustodyStartupRecoveryPlanner = require(script.Parent.Parent.Services.CustodyStartupRecoveryPlanner)
local CustodyTransferService = require(script.Parent.Parent.Services.CustodyTransferService)
local ProvenanceLedgerService = require(script.Parent.Parent.Services.ProvenanceLedgerService)
local RecoveryGenerationService = require(script.Parent.Parent.Services.RecoveryGenerationService)
local SalvageGuaranteeService = require(script.Parent.Parent.Services.SalvageGuaranteeService)

local CustodyStartupRecoveryPlannerTest = {}

local OP_A = "op_80000000-0000-4000-8000-000000000001"
local OP_B = "op_80000000-0000-4000-8000-000000000002"
local OP_C = "op_80000000-0000-4000-8000-000000000003"
local OP_D = "op_80000000-0000-4000-8000-000000000004"
local OP_E = "op_80000000-0000-4000-8000-000000000005"
local RUN_1 = "op_80000000-0000-4000-8000-000000000101"
local RUN_2 = "op_80000000-0000-4000-8000-000000000102"
local RUN_3 = "op_80000000-0000-4000-8000-000000000103"
local RUN_4 = "op_80000000-0000-4000-8000-000000000104"
local GENESIS_A = "op_90000000-0000-4000-8000-000000000001"
local GENESIS_B = "op_90000000-0000-4000-8000-000000000002"
local TRANSFER_A = "op_90000000-0000-4000-8000-000000000101"
local TRANSFER_B = "op_90000000-0000-4000-8000-000000000102"
local INTEGRATION_RUN_1 = "op_90000000-0000-4000-8000-000000000201"
local INTEGRATION_RUN_2 = "op_90000000-0000-4000-8000-000000000202"

local function copy(value: any): any
	if type(value) ~= "table" then return value end
	local result = {}
	for key, child in value do result[copy(key)] = copy(child) end
	return result
end

local function sequence(values: {any})
	local index = 0
	return function()
		index += 1
		return values[index]
	end
end

local function entryByOperation(report: any, operationId: string)
	for _, entry in report.entries do if entry.operationId == operationId then return entry end end
	return nil
end

local function fakeRepository(operationIds: {string})
	return {
		listOperationIds = function()
			return Result.ok(copy(operationIds))
		end,
	}
end

local function generatedRecovery(operationId: string, firstSeed: number, timestamp: number)
	for seed = firstSeed, firstSeed + 200 do
		local generated = RecoveryGenerationService.generate(WreckPoolRegistry.byId.collector_recovery, {
			operationId = operationId,
			playerUserId = 123,
			seed = seed,
			timestamp = timestamp,
			guaranteeState = SalvageGuaranteeService.createState(),
		}, ContentRegistry)
		if generated.ok and #generated.value.partRecords >= 3 then return generated.value end
	end
	error("planner fixture must generate at least three installed parts", 2)
end

local function committedSnapshot(recovery: any, operationId: string, timestamp: number)
	local journal = MemoryCustodyJournalAdapter.new({ clock = function() return timestamp end })
	local ledger = ProvenanceLedgerService.new({
		clock = function() return timestamp end,
		custodyJournal = journal,
	})
	assert(ledger:registerRecovery(recovery).ok, "planner source baseline must register")
	local transfer = CustodyTransferService.new({
		provenanceLedger = ledger,
		clock = function() return timestamp end,
	})
	local outcome = transfer:transferVehicleBundle({
		operationId = operationId,
		actorUserId = 123,
		vehicleId = recovery.vehicleRecord.uid,
		expectedOwnerUserId = 123,
		newOwnerUserId = 456,
	}, recovery.vehicleRecord, recovery.partRecords)
	assert(outcome.ok, "planner source transfer must commit")
	return {
		schemaVersion = CustodySnapshotTypes.CURRENT_SCHEMA_VERSION,
		operationId = operationId,
		baselineRecovery = copy(recovery),
		journalEntry = copy(journal:get(operationId).value),
		transactionRecord = copy(transfer:getTransaction(operationId).value),
		capturedAt = timestamp + 1,
	}
end

local function historiesHaveCount(ledger: any, recovery: any, expected: number): boolean
	local vehicleHistory = ledger:getHistory(ProvenanceTypes.EntityTypes.Vehicle, recovery.vehicleRecord.uid)
	if not vehicleHistory.ok or #vehicleHistory.value ~= expected then return false end
	for _, partRecord in recovery.partRecords do
		local history = ledger:getHistory(ProvenanceTypes.EntityTypes.Part, partRecord.uid)
		if not history.ok or #history.value ~= expected then return false end
	end
	return true
end

function CustodyStartupRecoveryPlannerTest.run(): number
	local checks = 0
	local function check(condition: boolean, message: string)
		if not condition then error(message, 2) end
		checks += 1
	end

	check(BuildConfig.BuildVersion == "0.4.7-custody-startup-recovery"
		or BuildConfig.BuildVersion == "0.4.8-custody-recovery-lease", "startup recovery build version must remain on an approved descendant")
	check(BuildConfig.FeatureFlagVersion >= 11 and FeatureFlags.CustodyStartupRecoveryInfrastructure, "startup recovery infrastructure must remain versioned and enabled")
	check(FeatureFlags.CustodySnapshotInfrastructure and not FeatureFlags.Persistence
		and not FeatureFlags.RemoteEndpoints and not FeatureFlags.AnalyticsDispatch, "startup recovery must preserve scope locks")
	check(CustodyRecoveryPlannerTypes.CURRENT_SCHEMA_VERSION == 2
		and CustodyRecoveryPlannerTypes.QUARANTINE_SCHEMA_VERSION == 1, "startup recovery report evolution and quarantine schema must be explicit")
	check(CustodyRecoveryPlannerConfig.Version == 1
		and CustodyRecoveryPlannerConfig.MaxOperationsPerRun == 64
		and CustodyRecoveryPlannerConfig.MaxAttemptsPerOperation == 3
		and CustodyRecoveryPlannerConfig.MaxReports == 64
		and CustodyRecoveryPlannerConfig.MaxQuarantineEntries == 64, "startup recovery bounds must be configured")
	check(CustodyRecoveryPlannerConfig.RetryableCodes[ErrorCodes.PERSISTENCE_UNAVAILABLE]
		and not CustodyRecoveryPlannerConfig.RetryableCodes[ErrorCodes.CONFLICT], "retry classification must distinguish transient and permanent failures")

	-- Unsorted operations are processed deterministically; failures do not starve later operations.
	local executorAttempts = {}
	local fakeHydration = {}
	function fakeHydration:hydrateAndReconcile(operationId: string)
		executorAttempts[operationId] = (executorAttempts[operationId] or 0) + 1
		local attempt = executorAttempts[operationId]
		if operationId == OP_A then
			local success = Result.ok(true)
			if attempt > 1 then success.replayed = true end
			return success
		elseif operationId == OP_B then
			if attempt < 3 then return Result.err(ErrorCodes.PERSISTENCE_UNAVAILABLE, "error.test.transient_b") end
			local success = Result.ok(true)
			if attempt > 3 then success.replayed = true end
			return success
		elseif operationId == OP_C then
			return Result.err(ErrorCodes.CONFLICT, "error.test.permanent_c")
		elseif operationId == OP_D then
			if attempt == 1 then error("simulated executor exception") end
			local success = Result.ok(true)
			if attempt > 2 then success.replayed = true end
			return success
		end
		return Result.err(ErrorCodes.INTERNAL_FAILURE, "error.test.transient_e")
	end
	local planner = CustodyStartupRecoveryPlanner.new({
		snapshotRepository = fakeRepository({ OP_E, OP_C, OP_A, OP_D, OP_B }),
		hydrationService = fakeHydration,
		clock = sequence({ 130_000, 130_001, 130_010, 130_011, 130_020, 130_021, 130_030, 130_031 }),
		runIdFactory = sequence({ RUN_1, RUN_2, RUN_3, RUN_4 }),
	})
	local first = planner:run()
	check(first.ok and first.value.runId == RUN_1 and table.isfrozen(first.value), "first planner report must be immutable and identified")
	check(CustodyRecoveryPlannerValidator.validateReport(first.value).ok, "first planner report must validate")
	check(first.value.listedCount == 5 and first.value.consideredCount == 5 and first.value.attemptedCount == 5, "first run must consider every listed operation")
	check(first.value.recoveredCount == 1 and first.value.deferredCount == 3
		and first.value.quarantinedCount == 1 and first.value.replayedCount == 0, "first run summary must classify every outcome")
	check(first.value.entries[1].operationId == OP_A and first.value.entries[5].operationId == OP_E, "planner must sort untrusted repository order")
	check(entryByOperation(first.value, OP_C).status == "Quarantined" and entryByOperation(first.value, OP_C).attempted, "permanent conflict must quarantine immediately")
	check(entryByOperation(first.value, OP_D).status == "Deferred" and executorAttempts[OP_E] == 1, "executor exception must not starve later operations")
	check(entryByOperation(first.value, OP_B).attemptCount == 1 and entryByOperation(first.value, OP_E).attemptCount == 1, "transient attempts must be tracked")

	local second = planner:run()
	check(second.ok and CustodyRecoveryPlannerValidator.validateReport(second.value).ok, "second planner report must validate")
	check(second.value.attemptedCount == 4 and second.value.recoveredCount == 1 and second.value.replayedCount == 1
		and second.value.deferredCount == 2 and second.value.skippedQuarantinedCount == 1, "second run must retry transients and skip quarantine")
	check(entryByOperation(second.value, OP_C).attempted == false and executorAttempts[OP_C] == 1, "quarantined operation must not execute again")
	check(entryByOperation(second.value, OP_D).status == "Recovered" and entryByOperation(second.value, OP_D).attemptCount == 2, "transient executor exception must recover later")

	local third = planner:run()
	check(third.ok and third.value.recoveredCount == 1 and third.value.replayedCount == 2
		and third.value.quarantinedCount == 2 and third.value.skippedQuarantinedCount == 1, "third run must recover B and exhaust E")
	check(entryByOperation(third.value, OP_B).status == "Recovered" and entryByOperation(third.value, OP_B).attemptCount == 3, "third transient attempt may recover")
	check(entryByOperation(third.value, OP_E).status == "Quarantined" and entryByOperation(third.value, OP_E).attemptCount == 3, "retry exhaustion must quarantine")
	local fourth = planner:run()
	check(fourth.ok and fourth.value.replayedCount == 3 and fourth.value.skippedQuarantinedCount == 2, "settled operations replay while quarantined operations stay isolated")
	check(executorAttempts[OP_C] == 1 and executorAttempts[OP_E] == 3, "quarantine must bound future executor attempts")

	local quarantine = planner:listQuarantine()
	check(quarantine.ok and #quarantine.value == 2 and table.isfrozen(quarantine.value), "quarantine view must be bounded and frozen")
	check(quarantine.value[1].operationId == OP_C and quarantine.value[2].operationId == OP_E, "quarantine view must be deterministic")
	check(CustodyRecoveryPlannerValidator.validateQuarantineRecord(quarantine.value[1]).ok, "quarantine record must validate independently")
	check(planner:getReport(RUN_1).ok and table.isfrozen(planner:getReport(RUN_1).value.entries), "stored report must return a frozen copy")
	check(planner:getReport("op_bad").code == ErrorCodes.VALIDATION_FAILED, "report lookup must validate run ID")
	check(planner:getReport(INTEGRATION_RUN_1).code == ErrorCodes.NOT_FOUND, "missing report must fail closed")

	-- Report and quarantine validators reject tampering.
	local injectedReport = copy(first.value)
	injectedReport.serverBypass = true
	check(not CustodyRecoveryPlannerValidator.validateReport(injectedReport).ok, "report must reject unknown fields")
	local wrongSummary = copy(first.value)
	wrongSummary.recoveredCount += 1
	check(CustodyRecoveryPlannerValidator.validateReport(wrongSummary).code == ErrorCodes.CONFLICT, "report counts must match entries")
	local unsortedReport = copy(first.value)
	unsortedReport.entries[1], unsortedReport.entries[2] = unsortedReport.entries[2], unsortedReport.entries[1]
	check(not CustodyRecoveryPlannerValidator.validateReport(unsortedReport).ok, "report entries must remain sorted and unique")
	local forgedSuccess = copy(first.value)
	local recoveredEntry = entryByOperation(forgedSuccess, OP_A)
	recoveredEntry.code = ErrorCodes.CONFLICT
	recoveredEntry.messageKey = "error.test.forged"
	check(not CustodyRecoveryPlannerValidator.validateReport(forgedSuccess).ok, "successful report entry cannot carry a hidden failure")
	local forgedSkip = copy(first.value)
	entryByOperation(forgedSkip, OP_B).attempted = false
	check(not CustodyRecoveryPlannerValidator.validateReport(forgedSkip).ok, "deferred entry must represent a real attempt")
	local injectedQuarantine = copy(quarantine.value[1])
	injectedQuarantine.ownerUserId = 999
	check(not CustodyRecoveryPlannerValidator.validateQuarantineRecord(injectedQuarantine).ok, "quarantine record must reject unknown fields")

	-- Enumeration, clocks, run identity, and configured budgets fail before unsafe work.
	local duplicateCalls = 0
	local countingHydration = { hydrateAndReconcile = function(_: any, _: string)
		duplicateCalls += 1
		return Result.ok(true)
	end }
	local duplicatePlanner = CustodyStartupRecoveryPlanner.new({
		snapshotRepository = fakeRepository({ OP_A, OP_A }),
		hydrationService = countingHydration,
		runIdFactory = function() return RUN_1 end,
		clock = function() return 131_000 end,
	})
	check(duplicatePlanner:run().code == ErrorCodes.VALIDATION_FAILED and duplicateCalls == 0, "duplicate operation index must fail before execution")
	local invalidIndexPlanner = CustodyStartupRecoveryPlanner.new({
		snapshotRepository = fakeRepository({ "op_bad" }),
		hydrationService = countingHydration,
		runIdFactory = function() return RUN_1 end,
		clock = function() return 131_000 end,
	})
	check(invalidIndexPlanner:run().code == ErrorCodes.VALIDATION_FAILED and duplicateCalls == 0, "invalid operation index must fail before execution")
	local oversizedIndex = {}
	for index = 1, CustodyRecoveryPlannerConfig.MaxQuarantineEntries + 1 do
		table.insert(oversizedIndex, string.format("op_81000000-0000-4000-8000-%012x", index))
	end
	local oversizedPlanner = CustodyStartupRecoveryPlanner.new({
		snapshotRepository = fakeRepository(oversizedIndex),
		hydrationService = countingHydration,
		runIdFactory = function() return RUN_1 end,
		clock = function() return 131_000 end,
	})
	check(oversizedPlanner:run().code == ErrorCodes.VALIDATION_FAILED and duplicateCalls == 0, "oversized operation index must fail before execution")
	local throwingRepository = { listOperationIds = function() error("simulated index outage") end }
	local throwingPlanner = CustodyStartupRecoveryPlanner.new({
		snapshotRepository = throwingRepository,
		hydrationService = countingHydration,
		runIdFactory = function() return RUN_1 end,
		clock = function() return 131_000 end,
	})
	check(throwingPlanner:run().code == ErrorCodes.INTERNAL_FAILURE and duplicateCalls == 0, "repository exception must fail before execution")
	local failedRepository = { listOperationIds = function() return Result.err(ErrorCodes.PERSISTENCE_UNAVAILABLE, "error.test.index") end }
	local failedPlanner = CustodyStartupRecoveryPlanner.new({
		snapshotRepository = failedRepository,
		hydrationService = countingHydration,
		runIdFactory = function() return RUN_1 end,
		clock = function() return 131_000 end,
	})
	check(failedPlanner:run().code == ErrorCodes.PERSISTENCE_UNAVAILABLE and duplicateCalls == 0, "repository failure must propagate safely")

	local budgetCalls = {}
	local budgetHydration = { hydrateAndReconcile = function(_: any, operationId: string)
		table.insert(budgetCalls, operationId)
		return Result.ok(true)
	end }
	local budgetPlanner = CustodyStartupRecoveryPlanner.new({
		snapshotRepository = fakeRepository({ OP_C, OP_A, OP_B }),
		hydrationService = budgetHydration,
		maxOperationsPerRun = 2,
		runIdFactory = sequence({ RUN_1, RUN_2 }),
		clock = function() return 131_000 end,
	})
	local budgetReport = budgetPlanner:run()
	check(budgetReport.ok and budgetReport.value.consideredCount == 2 and budgetReport.value.remainingCount == 1, "per-run budget must report remaining operations")
	check(budgetCalls[1] == OP_A and budgetCalls[2] == OP_B and #budgetCalls == 2, "per-run budget must apply after deterministic sorting")
	local secondBudgetReport = budgetPlanner:run()
	check(secondBudgetReport.ok and entryByOperation(secondBudgetReport.value, OP_C) ~= nil, "round-robin budget must reach a later operation on the next run")
	check(budgetCalls[3] == OP_C and #budgetCalls == 4, "resumable cursor order must not starve a later snapshot")

	local collisionCalls = 0
	local collisionHydration = { hydrateAndReconcile = function()
		collisionCalls += 1
		return Result.ok(true)
	end }
	local collisionPlanner = CustodyStartupRecoveryPlanner.new({
		snapshotRepository = fakeRepository({ OP_A }),
		hydrationService = collisionHydration,
		runIdFactory = function() return RUN_1 end,
		clock = function() return 131_000 end,
	})
	check(collisionPlanner:run().ok, "run identity fixture must complete first report")
	check(collisionPlanner:run().code == ErrorCodes.CONFLICT and collisionCalls == 1, "reused run ID must fail before another recovery attempt")
	local capacityPlanner = CustodyStartupRecoveryPlanner.new({
		snapshotRepository = fakeRepository({}),
		hydrationService = countingHydration,
		maxReports = 1,
		runIdFactory = sequence({ RUN_1, RUN_2 }),
		clock = function() return 131_000 end,
	})
	check(capacityPlanner:run().ok and capacityPlanner:run().code == ErrorCodes.INVALID_STATE, "report capacity must be bounded")
	local invalidRunPlanner = CustodyStartupRecoveryPlanner.new({
		snapshotRepository = fakeRepository({ OP_A }),
		hydrationService = countingHydration,
		runIdFactory = function() return "bad" end,
		clock = function() return 131_000 end,
	})
	check(invalidRunPlanner:run().code == ErrorCodes.INTERNAL_FAILURE, "invalid server run ID must fail before execution")
	local startClockPlanner = CustodyStartupRecoveryPlanner.new({
		snapshotRepository = fakeRepository({ OP_A }),
		hydrationService = countingHydration,
		runIdFactory = function() return RUN_1 end,
		clock = function() error("simulated start clock outage") end,
	})
	check(startClockPlanner:run().code == ErrorCodes.INTERNAL_FAILURE, "start clock outage must fail before execution")
	local clockCalls = 0
	local degradedClockPlanner = CustodyStartupRecoveryPlanner.new({
		snapshotRepository = fakeRepository({}),
		hydrationService = countingHydration,
		runIdFactory = function() return RUN_1 end,
		clock = function()
			clockCalls += 1
			if clockCalls > 1 then error("simulated completion clock outage") end
			return 131_100
		end,
	})
	local degradedReport = degradedClockPlanner:run()
	check(degradedReport.ok and degradedReport.value.clockDegraded
		and degradedReport.value.completedAt == degradedReport.value.startedAt, "completion clock outage must preserve an auditable report")
	check(not pcall(function() CustodyStartupRecoveryPlanner.new({ snapshotRepository = {}, hydrationService = {} }) end), "planner must reject invalid dependencies")
	check(not pcall(function() CustodyStartupRecoveryPlanner.new({
		snapshotRepository = fakeRepository({}), hydrationService = countingHydration, maxAttemptsPerOperation = 0,
	}) end), "planner must reject invalid attempt bounds")

	-- Real committed snapshots enumerate, hydrate, reconcile, and replay in deterministic order.
	local recoveryA = generatedRecovery(GENESIS_A, 1_501, 132_000)
	local recoveryB = generatedRecovery(GENESIS_B, 1_801, 132_100)
	local snapshotA = committedSnapshot(recoveryA, TRANSFER_A, 132_200)
	local snapshotB = committedSnapshot(recoveryB, TRANSFER_B, 132_300)
	local snapshotRepository = MemoryCustodySnapshotRepository.new()
	check(snapshotRepository:save(snapshotB).ok and snapshotRepository:save(snapshotA).ok, "integration snapshots must save in reverse order")
	local operationIndex = snapshotRepository:listOperationIds()
	check(operationIndex.ok and operationIndex.value[1] == TRANSFER_A and operationIndex.value[2] == TRANSFER_B
		and table.isfrozen(operationIndex.value), "memory repository enumeration must be sorted and frozen")
	local targetJournal = MemoryCustodyJournalAdapter.new({ clock = function() return 132_500 end })
	local targetLedger = ProvenanceLedgerService.new({ clock = function() return 132_500 end, custodyJournal = targetJournal })
	local targetRecovery = CustodyRecoveryService.new({ custodyJournal = targetJournal, provenanceLedger = targetLedger })
	local targetTransfer = CustodyTransferService.new({
		provenanceLedger = targetLedger,
		custodyRecoveryService = targetRecovery,
		clock = function() return 132_500 end,
	})
	local targetHydration = CustodySnapshotHydrationService.new({
		snapshotRepository = snapshotRepository,
		custodyJournal = targetJournal,
		provenanceLedger = targetLedger,
		custodyTransferService = targetTransfer,
	})
	local integrationPlanner = CustodyStartupRecoveryPlanner.new({
		snapshotRepository = snapshotRepository,
		hydrationService = targetHydration,
		runIdFactory = sequence({ INTEGRATION_RUN_1, INTEGRATION_RUN_2 }),
		clock = sequence({ 132_500, 132_501, 132_510, 132_511 }),
	})
	local integrated = integrationPlanner:run()
	check(integrated.ok and integrated.value.recoveredCount == 2 and integrated.value.entries[1].operationId == TRANSFER_A, "startup planner must recover real snapshots in deterministic order")
	check(historiesHaveCount(targetLedger, recoveryA, 2) and historiesHaveCount(targetLedger, recoveryB, 2), "startup planner must restore complete independent lineage")
	check(targetLedger:getCurrentOwner(ProvenanceTypes.EntityTypes.Vehicle, recoveryA.vehicleRecord.uid).value == 456
		and targetLedger:getCurrentOwner(ProvenanceTypes.EntityTypes.Vehicle, recoveryB.vehicleRecord.uid).value == 456, "startup planner must restore both destination owners")
	for _, recovery in { recoveryA, recoveryB } do
		local operationId = if recovery == recoveryA then TRANSFER_A else TRANSFER_B
		local entry = targetJournal:get(operationId)
		check(entry.ok and entry.value.status == "Committed", "startup planner must acknowledge every journal")
		for _, projectedPart in entry.value.writeSet.partRecords do
			local originalFloat = nil
			for _, baselinePart in recovery.partRecords do
				if baselinePart.uid == projectedPart.uid then originalFloat = baselinePart.originalFloat break end
			end
			check(originalFloat == projectedPart.originalFloat, "startup recovery must preserve permanent part float")
		end
	end
	local integratedReplay = integrationPlanner:run()
	check(integratedReplay.ok and integratedReplay.value.replayedCount == 2 and integratedReplay.value.recoveredCount == 0, "startup planner exact rerun must replay both operations")
	check(historiesHaveCount(targetLedger, recoveryA, 2) and historiesHaveCount(targetLedger, recoveryB, 2), "startup planner replay must not duplicate lineage")
	check(#integrationPlanner:listQuarantine().value == 0, "valid integrated recovery must leave quarantine empty")

	return checks
end

return table.freeze(CustodyStartupRecoveryPlannerTest)
