--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local BuildConfig = require(Shared.Config.BuildConfig)
local CustodyRecoveryLeaseConfig = require(Shared.Config.CustodyRecoveryLeaseConfig)
local FeatureFlags = require(Shared.Config.FeatureFlags)
local CustodyRecoveryLeaseTypes = require(Shared.Types.CustodyRecoveryLeaseTypes)
local CustodyRecoveryPlannerTypes = require(Shared.Types.CustodyRecoveryPlannerTypes)
local ErrorCodes = require(Shared.Util.ErrorCodes)
local Result = require(Shared.Util.Result)
local CustodyRecoveryLeaseValidator = require(Shared.Validation.CustodyRecoveryLeaseValidator)
local CustodyRecoveryPlannerValidator = require(Shared.Validation.CustodyRecoveryPlannerValidator)
local MemoryCustodyRecoveryLeaseStore = require(script.Parent.Parent.Adapters.MemoryCustodyRecoveryLeaseStore)
local CustodyStartupRecoveryPlanner = require(script.Parent.Parent.Services.CustodyStartupRecoveryPlanner)

local CustodyRecoveryLeaseTest = {}

local OP_A = "op_a0000000-0000-4000-8000-000000000001"
local OP_B = "op_a0000000-0000-4000-8000-000000000002"
local OP_C = "op_a0000000-0000-4000-8000-000000000003"
local OP_D = "op_a0000000-0000-4000-8000-000000000004"
local RUN_A = "op_b0000000-0000-4000-8000-000000000001"
local RUN_B = "op_b0000000-0000-4000-8000-000000000002"
local RUN_C = "op_b0000000-0000-4000-8000-000000000003"
local RUN_D = "op_b0000000-0000-4000-8000-000000000004"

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

local function fakeRepository(operationIds: {string})
	return {
		listOperationIds = function()
			return Result.ok(copy(operationIds))
		end,
	}
end

local function leaseStoreProxy(backing: any, acquireOverride: any)
	return {
		acquire = acquireOverride,
		getActiveLease = function() return backing:getActiveLease() end,
		requestCancellation = function(_: any, ...) return backing:requestCancellation(...) end,
		isCancellationRequested = function(_: any, ...) return backing:isCancellationRequested(...) end,
		checkpoint = function(_: any, ...) return backing:checkpoint(...) end,
		getCursor = function() return backing:getCursor() end,
		release = function(_: any, ...) return backing:release(...) end,
	}
end

function CustodyRecoveryLeaseTest.run(): number
	local checks = 0
	local function check(condition: boolean, message: string)
		if not condition then error(message, 2) end
		checks += 1
	end

	check(BuildConfig.BuildVersion == "0.4.8-custody-recovery-lease", "recovery lease build version must be explicit")
	check(BuildConfig.FeatureFlagVersion == 12
		and FeatureFlags.CustodyRecoveryLeaseInfrastructure, "recovery lease infrastructure must be versioned and enabled")
	check(FeatureFlags.CustodyStartupRecoveryInfrastructure
		and not FeatureFlags.Persistence
		and not FeatureFlags.RemoteEndpoints
		and not FeatureFlags.EconomyMutations, "recovery lease must preserve scope locks")
	check(CustodyRecoveryLeaseConfig.Version == 1
		and CustodyRecoveryLeaseConfig.MaxEpoch == 2_147_483_647, "recovery lease bounds must be configured")
	check(CustodyRecoveryLeaseTypes.CURRENT_SCHEMA_VERSION == 1
		and CustodyRecoveryPlannerTypes.CURRENT_SCHEMA_VERSION == 2
		and CustodyRecoveryPlannerTypes.QUARANTINE_SCHEMA_VERSION == 1, "lease, report, and quarantine schemas must be explicit")

	-- The memory store issues monotonic epochs, rejects overlap, and preserves a closed cursor.
	local store = MemoryCustodyRecoveryLeaseStore.new({ maxEpoch = 3 })
	local initialCursor = store:getCursor()
	check(initialCursor.ok and initialCursor.value.epoch == 0
		and initialCursor.value.nextOperationId == nil
		and table.isfrozen(initialCursor.value), "initial cursor must be frozen and empty")
	check(CustodyRecoveryLeaseValidator.validateCursor(initialCursor.value).ok, "initial cursor must validate")
	check(store:getActiveLease().code == ErrorCodes.NOT_FOUND, "new store must not invent an active lease")
	check(store:acquire("bad", 100).code == ErrorCodes.VALIDATION_FAILED
		and store:acquire(RUN_A, -1).code == ErrorCodes.VALIDATION_FAILED, "lease acquisition must validate run identity and time")

	local firstLease = store:acquire(RUN_A, 100)
	check(firstLease.ok and firstLease.value.epoch == 1
		and firstLease.value.runId == RUN_A
		and not firstLease.value.cancelRequested
		and table.isfrozen(firstLease.value), "first lease must be frozen and epoch one")
	check(CustodyRecoveryLeaseValidator.validateLease(firstLease.value).ok, "active lease must validate")
	check(store:acquire(RUN_B, 101).code == ErrorCodes.CONFLICT, "overlapping lease acquisition must fail closed")
	check(store:isCancellationRequested(RUN_A, 1).ok
		and not store:isCancellationRequested(RUN_A, 1).value, "new lease must not start cancelled")
	check(store:requestCancellation(RUN_B, 1, 101).code == ErrorCodes.CONFLICT
		and store:requestCancellation(RUN_A, 2, 101).code == ErrorCodes.CONFLICT, "wrong run or epoch cannot cancel an active lease")
	check(store:requestCancellation(RUN_A, 1, 99).code == ErrorCodes.INVALID_STATE, "cancellation clock rewind must fail")

	local cancelledLease = store:requestCancellation(RUN_A, 1, 101)
	check(cancelledLease.ok and cancelledLease.value.cancelRequested
		and cancelledLease.value.cancelRequestedAt == 101, "exact token must request cancellation")
	local cancellationReplay = store:requestCancellation(RUN_A, 1, 102)
	check(cancellationReplay.ok and cancellationReplay.replayed == true
		and cancellationReplay.value.cancelRequestedAt == 101, "cancellation retry must be idempotent")
	check(store:isCancellationRequested(RUN_A, 1).value == true, "cancellation state must be observable by the active runner")
	check(store:checkpoint(RUN_A, 1, "bad", OP_A, 102).code == ErrorCodes.VALIDATION_FAILED
		and store:checkpoint(RUN_A, 1, OP_B, OP_A, 99).code == ErrorCodes.INVALID_STATE, "checkpoint must reject malformed IDs and time rewind")

	local firstCheckpoint = store:checkpoint(RUN_A, 1, OP_B, OP_A, 102)
	check(firstCheckpoint.ok and firstCheckpoint.value.epoch == 1
		and firstCheckpoint.value.nextOperationId == OP_B
		and firstCheckpoint.value.lastCompletedOperationId == OP_A, "checkpoint must bind cursor to the active epoch")
	check(store:getCursor().value.nextOperationId == OP_B
		and table.isfrozen(store:getCursor().value), "cursor reads must be immutable")
	check(store:release(RUN_B, 1).code == ErrorCodes.CONFLICT, "wrong run cannot release the lease")
	check(store:release(RUN_A, 1).ok
		and store:getActiveLease().code == ErrorCodes.NOT_FOUND, "exact release must clear the active lease")
	check(store:requestCancellation(RUN_A, 1, 103).code == ErrorCodes.NOT_FOUND, "released token cannot be reused")

	local secondLease = store:acquire(RUN_B, 50)
	check(secondLease.ok and secondLease.value.epoch == 2
		and secondLease.value.acquiredAt == 102, "new epoch must remain monotonic across a clock rewind")
	check(store:requestCancellation(RUN_A, 1, 103).code == ErrorCodes.CONFLICT
		and store:checkpoint(RUN_A, 1, OP_C, OP_B, 103).code == ErrorCodes.CONFLICT, "stale epoch cannot mutate a newer lease")
	check(store:checkpoint(RUN_B, 2, OP_C, OP_B, 103).ok
		and store:getCursor().value.epoch == 2, "current epoch must advance the cursor")
	check(store:release(RUN_B, 2).ok, "second lease must release")

	local boundedStore = MemoryCustodyRecoveryLeaseStore.new({ maxEpoch = 1 })
	check(boundedStore:acquire(RUN_A, 1).ok and boundedStore:release(RUN_A, 1).ok, "bounded epoch fixture must complete first lease")
	check(boundedStore:acquire(RUN_B, 2).code == ErrorCodes.INVALID_STATE, "epoch exhaustion must fail rather than wrap")
	check(not pcall(function() MemoryCustodyRecoveryLeaseStore.new({ maxEpoch = 0 }) end), "store must reject invalid epoch bounds")

	local injectedLease = copy(firstLease.value)
	injectedLease.ownerUserId = 999
	check(not CustodyRecoveryLeaseValidator.validateLease(injectedLease).ok, "lease validator must reject unknown fields")
	local inconsistentCancellation = copy(firstLease.value)
	inconsistentCancellation.cancelRequestedAt = 101
	check(CustodyRecoveryLeaseValidator.validateLease(inconsistentCancellation).code == ErrorCodes.INVALID_STATE, "lease validator must bind cancellation flag and timestamp")
	local invalidInitialCursor = copy(initialCursor.value)
	invalidInitialCursor.nextOperationId = OP_A
	check(CustodyRecoveryLeaseValidator.validateCursor(invalidInitialCursor).code == ErrorCodes.INVALID_STATE, "epoch-zero cursor cannot claim progress")
	local injectedCursor = copy(firstCheckpoint.value)
	injectedCursor.serverBypass = true
	check(not CustodyRecoveryLeaseValidator.validateCursor(injectedCursor).ok, "cursor validator must reject unknown fields")

	-- A shared lease prevents re-entrant planners from overlapping, then releases cleanly.
	local sharedStore = MemoryCustodyRecoveryLeaseStore.new()
	local nestedOutcome: any = nil
	local outerCalls = {}
	local innerCalls = 0
	local innerPlanner = CustodyStartupRecoveryPlanner.new({
		snapshotRepository = fakeRepository({ OP_A, OP_B }),
		hydrationService = {
			hydrateAndReconcile = function(_: any, _: string)
				innerCalls += 1
				return Result.ok(true)
			end,
		},
		leaseStore = sharedStore,
		runIdFactory = function() return RUN_B end,
		clock = sequence({ 201, 203, 204 }),
	})
	local outerPlanner = CustodyStartupRecoveryPlanner.new({
		snapshotRepository = fakeRepository({ OP_B, OP_A }),
		hydrationService = {
			hydrateAndReconcile = function(_: any, operationId: string)
				table.insert(outerCalls, operationId)
				if #outerCalls == 1 then nestedOutcome = innerPlanner:run() end
				return Result.ok(true)
			end,
		},
		leaseStore = sharedStore,
		runIdFactory = function() return RUN_A end,
		clock = sequence({ 200, 202 }),
	})
	local outerReport = outerPlanner:run()
	check(outerReport.ok and outerReport.value.leaseEpoch == 1
		and outerReport.value.recoveredCount == 2, "outer planner must complete under epoch one")
	check(nestedOutcome ~= nil and nestedOutcome.code == ErrorCodes.CONFLICT
		and innerCalls == 0, "overlapping planner must fail before recovery execution")
	check(outerCalls[1] == OP_A and outerCalls[2] == OP_B, "first cursor window must execute deterministically")
	check(sharedStore:getActiveLease().code == ErrorCodes.NOT_FOUND, "successful planner must release its lease")
	local innerAfterRelease = innerPlanner:run()
	check(innerAfterRelease.ok and innerAfterRelease.value.leaseEpoch == 2
		and innerCalls == 2, "waiting planner may acquire the next epoch after release")
	check(CustodyRecoveryPlannerValidator.validateReport(innerAfterRelease.value).ok, "leased planner report must validate")

	-- Cancellation is cooperative between operations and the next run resumes at the checkpoint.
	local cancellationCalls = {}
	local shouldRequestCancellation = true
	local cancellationPlanner: any = nil
	cancellationPlanner = CustodyStartupRecoveryPlanner.new({
		snapshotRepository = fakeRepository({ OP_C, OP_A, OP_B }),
		hydrationService = {
			hydrateAndReconcile = function(_: any, operationId: string)
				table.insert(cancellationCalls, operationId)
				if shouldRequestCancellation then
					shouldRequestCancellation = false
					local active = cancellationPlanner:getActiveLease()
					assert(active.ok, "cancellation fixture must observe active lease")
					assert(cancellationPlanner:requestCancellation(active.value.runId, active.value.epoch).ok, "cancellation fixture must request stop")
				end
				return Result.ok(true)
			end,
		},
		runIdFactory = sequence({ RUN_A, RUN_B }),
		clock = sequence({ 300, 301, 302, 303, 304 }),
	})
	local cancelledReport = cancellationPlanner:run()
	check(cancelledReport.ok and cancelledReport.value.cancelled
		and cancelledReport.value.consideredCount == 1
		and cancelledReport.value.remainingCount == 2, "cancellation must stop before the next operation")
	check(cancelledReport.value.cursorBeforeOperationId == nil
		and cancelledReport.value.cursorAfterOperationId == OP_B, "cancelled run must persist the next unprocessed operation")
	check(cancellationCalls[1] == OP_A and #cancellationCalls == 1, "cancellation must not interrupt or duplicate the current operation")
	check(CustodyRecoveryPlannerValidator.validateReport(cancelledReport.value).ok, "cancelled report must validate")
	local resumedReport = cancellationPlanner:run()
	check(resumedReport.ok and not resumedReport.value.cancelled
		and resumedReport.value.cursorBeforeOperationId == OP_B
		and resumedReport.value.consideredCount == 3, "next epoch must resume from the saved cursor")
	check(cancellationCalls[2] == OP_B and cancellationCalls[3] == OP_C
		and cancellationCalls[4] == OP_A, "resumed execution must follow the circular cursor order")
	check(resumedReport.value.leaseEpoch == 2
		and cancellationPlanner:getCursor().value.epoch == 2, "resumed cursor must bind to the new epoch")

	local forgedPartial = copy(cancelledReport.value)
	forgedPartial.cancelled = false
	check(not CustodyRecoveryPlannerValidator.validateReport(forgedPartial).ok, "partial report cannot hide cancellation")
	local forgedEpoch = copy(cancelledReport.value)
	forgedEpoch.leaseEpoch = 0
	check(not CustodyRecoveryPlannerValidator.validateReport(forgedEpoch).ok, "report must reject invalid lease epoch")
	local forgedBudget = copy(cancelledReport.value)
	forgedBudget.operationBudget = 0
	check(not CustodyRecoveryPlannerValidator.validateReport(forgedBudget).ok, "report must reject invalid operation budget")
	local detachedCursor = copy(cancelledReport.value)
	detachedCursor.cursorAfterOperationId = nil
	check(not CustodyRecoveryPlannerValidator.validateReport(detachedCursor).ok, "non-empty report must retain its resume cursor")

	-- Cancellation before the first operation executes zero work and keeps the first cursor target.
	local preCancelledPlanner: any = nil
	local preCancelledHydrationCalls = 0
	local preCancelledRepository = {
		listOperationIds = function()
			local active = preCancelledPlanner:getActiveLease()
			assert(active.ok, "enumeration must observe active lease")
			assert(preCancelledPlanner:requestCancellation(active.value.runId, active.value.epoch).ok, "enumeration must request cancellation")
			return Result.ok({ OP_B, OP_A })
		end,
	}
	preCancelledPlanner = CustodyStartupRecoveryPlanner.new({
		snapshotRepository = preCancelledRepository,
		hydrationService = {
			hydrateAndReconcile = function()
				preCancelledHydrationCalls += 1
				return Result.ok(true)
			end,
		},
		runIdFactory = function() return RUN_C end,
		clock = sequence({ 400, 401, 402 }),
	})
	local preCancelled = preCancelledPlanner:run()
	check(preCancelled.ok and preCancelled.value.cancelled
		and preCancelled.value.consideredCount == 0
		and preCancelled.value.cursorAfterOperationId == OP_A, "pre-work cancellation must retain the first resume target")
	check(preCancelledHydrationCalls == 0, "pre-work cancellation must execute no hydration")
	check(preCancelledPlanner:getActiveLease().code == ErrorCodes.NOT_FOUND, "cancelled run must release its lease")

	-- A missing cursor target advances to the next sorted operation, and failures still release the lease.
	local mutableOperations = { OP_A, OP_B, OP_C }
	local mutableCalls = {}
	local cursorPlanner = CustodyStartupRecoveryPlanner.new({
		snapshotRepository = {
			listOperationIds = function() return Result.ok(copy(mutableOperations)) end,
		},
		hydrationService = {
			hydrateAndReconcile = function(_: any, operationId: string)
				table.insert(mutableCalls, operationId)
				return Result.ok(true)
			end,
		},
		maxOperationsPerRun = 1,
		runIdFactory = sequence({ RUN_A, RUN_B }),
		clock = sequence({ 500, 501, 510, 511 }),
	})
	local firstCursorRun = cursorPlanner:run()
	check(firstCursorRun.ok and mutableCalls[1] == OP_A
		and firstCursorRun.value.cursorAfterOperationId == OP_B, "bounded run must checkpoint the next operation")
	mutableOperations = { OP_A, OP_C, OP_D }
	local secondCursorRun = cursorPlanner:run()
	check(secondCursorRun.ok and mutableCalls[2] == OP_C
		and secondCursorRun.value.cursorBeforeOperationId == OP_B, "missing cursor target must resume at the next sorted operation")
	check(secondCursorRun.value.cursorAfterOperationId == OP_D, "changed index must checkpoint its next valid target")

	local failureStore = MemoryCustodyRecoveryLeaseStore.new()
	local invalidIndexPlanner = CustodyStartupRecoveryPlanner.new({
		snapshotRepository = fakeRepository({ "bad" }),
		hydrationService = { hydrateAndReconcile = function() return Result.ok(true) end },
		leaseStore = failureStore,
		runIdFactory = function() return RUN_D end,
		clock = function() return 600 end,
	})
	check(invalidIndexPlanner:run().code == ErrorCodes.VALIDATION_FAILED, "invalid index must fail closed")
	check(failureStore:getActiveLease().code == ErrorCodes.NOT_FOUND, "failed run must release its lease")
	check(failureStore:getCursor().value.epoch == 0, "failure before selection must not forge cursor progress")

	local mismatchedBacking = MemoryCustodyRecoveryLeaseStore.new()
	local mismatchedPlanner = CustodyStartupRecoveryPlanner.new({
		snapshotRepository = fakeRepository({}),
		hydrationService = { hydrateAndReconcile = function() return Result.ok(true) end },
		leaseStore = leaseStoreProxy(mismatchedBacking, function(_: any, _: string, timestamp: number)
			return mismatchedBacking:acquire(RUN_A, timestamp)
		end),
		runIdFactory = function() return RUN_D end,
		clock = function() return 700 end,
	})
	check(mismatchedPlanner:run().code == ErrorCodes.CONFLICT, "store cannot substitute another run identity")
	check(mismatchedBacking:getActiveLease().code == ErrorCodes.NOT_FOUND, "run-link rejection must release the acquired lease")

	local malformedBacking = MemoryCustodyRecoveryLeaseStore.new()
	local malformedPlanner = CustodyStartupRecoveryPlanner.new({
		snapshotRepository = fakeRepository({}),
		hydrationService = { hydrateAndReconcile = function() return Result.ok(true) end },
		leaseStore = leaseStoreProxy(malformedBacking, function(_: any, runId: string, timestamp: number)
			local acquired = malformedBacking:acquire(runId, timestamp)
			local malformed = copy(acquired.value)
			malformed.serverBypass = true
			return Result.ok(malformed)
		end),
		runIdFactory = function() return RUN_D end,
		clock = function() return 800 end,
	})
	check(malformedPlanner:run().code == ErrorCodes.VALIDATION_FAILED, "malformed acquired lease must fail validation")
	check(malformedBacking:getActiveLease().code == ErrorCodes.NOT_FOUND, "malformed acquired lease must be released when its token is valid")

	check(not pcall(function() CustodyStartupRecoveryPlanner.new({
		snapshotRepository = fakeRepository({}),
		hydrationService = { hydrateAndReconcile = function() return Result.ok(true) end },
		leaseStore = {},
	}) end), "planner must reject an incomplete lease store")

	return checks
end

return table.freeze(CustodyRecoveryLeaseTest)
