--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local BuildConfig = require(Shared.Config.BuildConfig)
local FeatureFlags = require(Shared.Config.FeatureFlags)
local PartRemovalConfig = require(Shared.Config.PartRemovalConfig)
local ContentRegistry = require(Shared.Definitions.ContentRegistry)
local PartRecordTypes = require(Shared.Types.PartRecordTypes)
local PartRemovalTypes = require(Shared.Types.PartRemovalTypes)
local ProvenanceTypes = require(Shared.Types.ProvenanceTypes)
local TransactionTypes = require(Shared.Types.TransactionTypes)
local ErrorCodes = require(Shared.Util.ErrorCodes)
local PartRemovalReceiptValidator = require(Shared.Validation.PartRemovalReceiptValidator)
local PartRemovalWriteSetValidator = require(Shared.Validation.PartRemovalWriteSetValidator)
local RecoveryResultValidator = require(Shared.Validation.RecoveryResultValidator)
local WreckPoolRegistry = require(script.Parent.Parent.Definitions.WreckPoolRegistry)
local PartInstanceService = require(script.Parent.Parent.Services.PartInstanceService)
local PartRemovalService = require(script.Parent.Parent.Services.PartRemovalService)
local ProvenanceLedgerService = require(script.Parent.Parent.Services.ProvenanceLedgerService)
local RecoveryGenerationService = require(script.Parent.Parent.Services.RecoveryGenerationService)
local SalvageGuaranteeService = require(script.Parent.Parent.Services.SalvageGuaranteeService)

local PartRemovalFoundationTest = {}

local OWNER_USER_ID = 123
local OTHER_USER_ID = 789
local GENESIS_OPERATION = "op_40000000-0000-4000-8000-000000000001"
local DISCOVERY_OPERATION = "op_40000000-0000-4000-8000-000000000002"
local REMOVAL_OPERATION = "op_40000000-0000-4000-8000-000000000003"
local CHANGED_OPERATION = "op_40000000-0000-4000-8000-000000000004"
local UNAUTHORIZED_OPERATION = "op_40000000-0000-4000-8000-000000000005"
local STATE_OPERATION = "op_40000000-0000-4000-8000-000000000006"
local UNDISCOVERED_OPERATION = "op_40000000-0000-4000-8000-000000000007"
local LINK_OPERATION = "op_40000000-0000-4000-8000-000000000008"
local LOCK_OPERATION = "op_40000000-0000-4000-8000-000000000009"
local CAPACITY_OPERATION = "op_40000000-0000-4000-8000-000000000010"
local FLOAT_TAMPER_OPERATION = "op_40000000-0000-4000-8000-000000000011"
local MATCH_TAMPER_OPERATION = "op_40000000-0000-4000-8000-000000000012"
local BATCH_OPERATION = "op_40000000-0000-4000-8000-000000000013"
local SINK_OPERATION = "op_40000000-0000-4000-8000-000000000014"
local LEGACY_SINK_OPERATION = "op_40000000-0000-4000-8000-000000000015"
local COLLISION_OPERATION = "op_40000000-0000-4000-8000-000000000016"
local REENTRANT_OPERATION = "op_40000000-0000-4000-8000-000000000017"
local SECOND_DISCOVERY_OPERATION = "op_40000000-0000-4000-8000-000000000018"
local SECOND_REMOVAL_OPERATION = "op_40000000-0000-4000-8000-000000000019"
local LINK_PART_OPERATION = "op_40000000-0000-4000-8000-000000000020"
local PART_LOCK_OPERATION = "op_40000000-0000-4000-8000-000000000021"
local WEAR_TAMPER_OPERATION = "op_40000000-0000-4000-8000-000000000022"
local COLLISION_EVENT_ID = "history_40000000-0000-4000-8000-000000000099"

local RECEIPT_FIELDS = {
	schemaVersion = true,
	operationId = true,
	vehicleId = true,
	itemInstanceId = true,
	partDefinitionId = true,
	slotDefinitionId = true,
	destinationDefinitionId = true,
	locationState = true,
	remainingInstalledPartCount = true,
	completedAt = true,
}

local FORBIDDEN_CLIENT_FIELDS = {
	originalFloat = true,
	minFloat = true,
	maxFloat = true,
	wearSeed = true,
	wearPatternSeed = true,
	mechanicalHealth = true,
	originalityType = true,
	matchingNumbers = true,
	originalVehicleId = true,
	originalVehicleSerial = true,
	ownerUserId = true,
	provenance = true,
	marketData = true,
	price = true,
	value = true,
}

local function copy(value: any): any
	if type(value) ~= "table" then return value end
	local result = {}
	for key, child in value do result[copy(key)] = copy(child) end
	return result
end

local function countEntries(value: any): number
	local count = 0
	for _ in value do count += 1 end
	return count
end

local function containsForbiddenClientField(value: any): boolean
	if type(value) ~= "table" then return false end
	for key, child in value do
		if type(key) == "string" and FORBIDDEN_CLIENT_FIELDS[key] then return true end
		if containsForbiddenClientField(child) then return true end
	end
	return false
end

local function generatedRecovery()
	for seed = 401, 900 do
		local generated = RecoveryGenerationService.generate(WreckPoolRegistry.byId.collector_recovery, {
			operationId = GENESIS_OPERATION,
			playerUserId = OWNER_USER_ID,
			seed = seed,
			timestamp = 120_000,
			guaranteeState = SalvageGuaranteeService.createState(),
		}, ContentRegistry)
		if generated.ok and #generated.value.partRecords >= 3 then
			for _, partRecord in generated.value.partRecords do
				local definition = ContentRegistry.parts[partRecord.definitionId]
				if definition.matchingNumbersEligible and partRecord.originalVehicleId ~= nil then
					return generated.value, partRecord.uid
				end
			end
		end
	end
	error("part-removal fixture must include three parts and an original serialized component", 2)
end

local function findPart(recovery: any, partId: string): any
	for _, partRecord in recovery.partRecords do
		if partRecord.uid == partId then return partRecord end
	end
	error("fixture part missing", 2)
end

local function anotherPart(recovery: any, partId: string): any
	for _, partRecord in recovery.partRecords do
		if partRecord.uid ~= partId then return partRecord end
	end
	error("second fixture part missing", 2)
end

local function request(operationId: string, recovery: any, partRecord: any, actorUserId: number?): any
	return {
		operationId = operationId,
		actorUserId = actorUserId or OWNER_USER_ID,
		vehicleId = recovery.vehicleRecord.uid,
		partId = partRecord.uid,
		slotDefinitionId = partRecord.location.slotDefinitionId,
	}
end

local function discoveryInput(operationId: string): any
	return {
		operationId = operationId,
		eventDefinitionId = ProvenanceTypes.EventDefinitionIds.Discovered,
		actorUserId = OWNER_USER_ID,
		expectedOwnerUserId = OWNER_USER_ID,
		discoveryDefinitionId = "inspection_collector_measurement",
	}
end

local function defaultEventIdFactory(): () -> string
	local eventNumber = 100
	return function()
		eventNumber += 1
		return string.format("history_41000000-0000-4000-8000-%012d", eventNumber)
	end
end

local function createLedger(recovery: any, ledgerOptions: any?): any
	local options = copy(ledgerOptions or {})
	options.clock = options.clock or function() return 120_100 end
	options.eventIdFactory = options.eventIdFactory or defaultEventIdFactory()
	local ledger = ProvenanceLedgerService.new(options)
	if not ledger:registerRecovery(recovery).ok then error("part-removal lineage registration failed", 2) end
	return ledger
end

local function prepareRecords(ledger: any, recovery: any, targetPartId: string, discoveryOperationId: string?): (any, any)
	local vehicleRecord = copy(recovery.vehicleRecord)
	vehicleRecord.state = "Stored"
	local partRecord = findPart(recovery, targetPartId)
	local discovered = ledger:append(partRecord, discoveryInput(discoveryOperationId or DISCOVERY_OPERATION))
	if not discovered.ok then error("part-removal discovery fixture failed", 2) end
	return vehicleRecord, discovered.value.record
end

local function historyCount(ledger: any, entityType: string, entityId: string): number
	local history = ledger:getHistory(entityType, entityId)
	if not history.ok then return -1 end
	return #history.value
end

function PartRemovalFoundationTest.run(): number
	local checks = 0
	local function check(condition: boolean, message: string)
		if not condition then error(message, 2) end
		checks += 1
	end

	check(BuildConfig.BuildVersion == "0.4.4-part-removal-foundation"
		or BuildConfig.BuildVersion == "0.5.2-recovery-discovery-part-removal"
		or BuildConfig.BuildVersion == "0.5.3-crane-recovery-loop-adapter", "part-removal build must remain on an approved descendant")
	check(BuildConfig.FeatureFlagVersion >= 8 and FeatureFlags.PartRemovalInfrastructure, "part-removal infrastructure must remain versioned and enabled")
	check((not FeatureFlags.RemoteEndpoints or (BuildConfig.Phase == 3 and FeatureFlags.CraneRecoveryVerticalSlice))
		and not FeatureFlags.Persistence and not FeatureFlags.EconomyMutations, "only the reviewed Phase 3 remotes may coexist; persistence and economy remain disabled")
	check((not FeatureFlags.Acquisition or (BuildConfig.Phase == 3 and FeatureFlags.CraneRecoveryVerticalSlice))
		and not FeatureFlags.Inspection and not FeatureFlags.Repairs, "only reviewed crane acquisition may be active; inspection and repairs remain gated")
	check(PartRemovalConfig.Version == 1 and PartRemovalConfig.DestinationDefinitionId == "player_part_storage", "part destination must be configured")
	check(PartRemovalConfig.MaximumRemovedPartHistory == 64, "part-removal history must remain bounded")
	check(PartRemovalConfig.AllowedVehicleStates.Stored and PartRemovalConfig.AllowedVehicleStates.InBay and PartRemovalConfig.AllowedVehicleStates.Dismantling, "active removal states must be explicit")
	check(not PartRemovalConfig.AllowedVehicleStates.InTransit and not PartRemovalConfig.AllowedVehicleStates.Scrapped, "delivery and terminal states must not permit removal")
	check(PartRemovalTypes.WRITE_SET_SCHEMA_VERSION == 1 and PartRemovalTypes.RECEIPT_SCHEMA_VERSION == 1, "part-removal contracts must be schema-versioned")
	local remoteCount = 0
	for _, descendant in Shared:GetDescendants() do
		if descendant:IsA("RemoteEvent") or descendant:IsA("RemoteFunction") then remoteCount += 1 end
	end
	check(remoteCount == 0, "part-removal source surface must introduce no remotes")

	local recovery, targetPartId = generatedRecovery()
	check(RecoveryResultValidator.validate(recovery).ok, "part-removal fixture recovery must validate")
	check(#recovery.partRecords >= 3, "fixture must retain several independently identified parts")
	local seenPartIds = {}
	for _, partRecord in recovery.partRecords do
		check(not seenPartIds[partRecord.uid], "generated part IDs must be globally unique inside the wreck")
		seenPartIds[partRecord.uid] = true
		check(recovery.vehicleRecord.installedPartIds[partRecord.location.slotDefinitionId] == partRecord.uid, "vehicle and exact part installation links must agree")
		local definition = ContentRegistry.parts[partRecord.definitionId]
		check(partRecord.originalFloat >= definition.minFloat and partRecord.originalFloat <= definition.maxFloat, "generated float must honor definition bounds")
	end
	local duplicateRecovery = copy(recovery)
	duplicateRecovery.partRecords[2].uid = duplicateRecovery.partRecords[1].uid
	check(not RecoveryResultValidator.validate(duplicateRecovery).ok, "duplicate ItemInstanceId records must fail closed")

	-- The authoritative operation moves one exact discovered instance and returns only a minimal client-safe receipt.
	local transactionRecords = {}
	local ledger = createLedger(recovery)
	local storedVehicle, discoveredPart = prepareRecords(ledger, recovery, targetPartId)
	local originalPart = findPart(recovery, targetPartId)
	local otherInstalledPart = anotherPart(recovery, targetPartId)
	local directRemovalBypass = ledger:append(discoveredPart, {
		operationId = CHANGED_OPERATION,
		eventDefinitionId = ProvenanceTypes.EventDefinitionIds.PartRemoved,
		actorUserId = OWNER_USER_ID,
		expectedOwnerUserId = OWNER_USER_ID,
		relatedVehicleId = storedVehicle.uid,
		slotDefinitionId = discoveredPart.location.slotDefinitionId,
		destinationDefinitionId = PartRemovalConfig.DestinationDefinitionId,
	})
	check(directRemovalBypass.code == ErrorCodes.VALIDATION_FAILED, "single-record ledger append must not bypass atomic part removal")
	check(historyCount(ledger, "Part", targetPartId) == 2, "blocked single-record removal must not append")
	local service = PartRemovalService.new({
		provenanceLedger = ledger,
		contentRegistry = ContentRegistry,
		clock = function() return 120_100 end,
		onTransactionRecord = function(record) table.insert(transactionRecords, copy(record)) end,
	})
	local removeRequest = request(REMOVAL_OPERATION, recovery, discoveredPart)
	local removed = service:removePart(removeRequest, storedVehicle, discoveredPart)
	check(removed.ok, "owner-authorized discovered installed part must be removable")
	check(PartRemovalReceiptValidator.validate(removed.value).ok, "client receipt must validate")
	check(table.isfrozen(removed.value), "client receipt must be frozen")
	check(countEntries(removed.value) == 10, "client receipt must expose exactly its approved fields")
	for fieldName in removed.value do check(RECEIPT_FIELDS[fieldName] == true, "client receipt must not expose an unapproved field") end
	check(not containsForbiddenClientField(removed.value), "client receipt must omit permanent identity, authority, value, and provenance facts")
	check(removed.value.itemInstanceId == targetPartId and removed.value.vehicleId == storedVehicle.uid, "receipt must identify the moved part and source vehicle")
	check(removed.value.locationState == PartRecordTypes.LocationStates.Inventory, "receipt must confirm owned part storage")
	check(removed.value.destinationDefinitionId == PartRemovalConfig.DestinationDefinitionId, "receipt must use server-owned destination")
	check(removed.value.remainingInstalledPartCount == #recovery.partRecords - 1, "receipt must report authoritative remaining installation count")

	local committed = service:getCommittedWriteSet(REMOVAL_OPERATION)
	check(committed.ok and PartRemovalWriteSetValidator.validate(committed.value).ok, "server write set must remain retrievable and valid")
	check(table.isfrozen(committed.value) and table.isfrozen(committed.value.events), "server write set must be recursively frozen")
	check(committed.value.vehicleRecord.installedPartIds[discoveredPart.location.slotDefinitionId] == nil, "vehicle slot must be cleared atomically")
	check(committed.value.vehicleRecord.installedPartIds[otherInstalledPart.location.slotDefinitionId] == otherInstalledPart.uid, "unrelated installed parts must remain linked")
	check(#committed.value.vehicleRecord.removedPartHistory == 1, "vehicle must append exactly one removal record")
	local removalHistory = committed.value.vehicleRecord.removedPartHistory[1]
	check(removalHistory.partId == targetPartId and removalHistory.operationId == REMOVAL_OPERATION, "removal evidence must reference the exact item and operation")
	check(committed.value.partRecord.uid == originalPart.uid, "removal must move the same unique ItemInstance rather than clone it")
	check(committed.value.partRecord.location.state == PartRecordTypes.LocationStates.Inventory, "removed part must enter owner storage")
	check(committed.value.partRecord.location.ownerUserId == OWNER_USER_ID, "part removal must not change ownership")
	check(committed.value.partRecord.location.vehicleId == nil and committed.value.partRecord.location.slotDefinitionId == nil, "stored part cannot remain installed simultaneously")
	check(committed.value.partRecord.originalFloat == originalPart.originalFloat, "removal must preserve exact permanent float")
	check(committed.value.partRecord.wearSeed == originalPart.wearSeed and committed.value.partRecord.wearPatternSeed == originalPart.wearPatternSeed, "removal must preserve exact wear identity")
	check(committed.value.partRecord.matchingNumbers == originalPart.matchingNumbers, "removal must preserve matching-numbers truth")
	check(committed.value.partRecord.originalVehicleId == originalPart.originalVehicleId and committed.value.partRecord.originalVehicleSerial == originalPart.originalVehicleSerial, "removal must preserve original-vehicle lineage")
	check(committed.value.partRecord.mechanicalHealth == originalPart.mechanicalHealth, "location movement must not alter mechanical health")
	check(PartInstanceService.validateMutation(discoveredPart, committed.value.partRecord, ContentRegistry.parts[originalPart.definitionId]).ok, "part instance mutation guard must accept only the location/history transition")
	check(committed.value.vehicleRecord.lockedByOperationId == nil and committed.value.partRecord.lockedByOperationId == nil, "successful settlement must release both operation locks")

	check(#committed.value.events == 2, "part removal must commit one vehicle event and one part event")
	local eventsByEntity = {}
	for _, event in committed.value.events do
		eventsByEntity[event.entityId] = event
		check(event.eventDefinitionId == ProvenanceTypes.EventDefinitionIds.PartRemoved, "removal lineage must use the bounded event definition")
		check(event.operationId == REMOVAL_OPERATION and event.ownerUserIdBefore == OWNER_USER_ID and event.ownerUserIdAfter == OWNER_USER_ID, "removal lineage must preserve owner and operation")
		check(event.recordedAt == committed.value.preparedAt, "atomic removal events must share one server timestamp")
	end
	check(eventsByEntity[storedVehicle.uid].context.relatedPartId == targetPartId, "vehicle event must point to removed part")
	check(eventsByEntity[targetPartId].context.relatedVehicleId == storedVehicle.uid, "part event must point to source vehicle")
	check(eventsByEntity[storedVehicle.uid].context.slotDefinitionId == discoveredPart.location.slotDefinitionId, "vehicle event must preserve source slot")
	check(eventsByEntity[targetPartId].context.destinationDefinitionId == PartRemovalConfig.DestinationDefinitionId, "part event must preserve destination")
	check(historyCount(ledger, "Vehicle", storedVehicle.uid) == 2, "vehicle lineage must append once")
	check(historyCount(ledger, "Part", targetPartId) == 3, "discovered part lineage must append once after discovery")
	check(ledger:getCurrentOwner("Vehicle", storedVehicle.uid).value == OWNER_USER_ID and ledger:getCurrentOwner("Part", targetPartId).value == OWNER_USER_ID, "ledger custody must remain unchanged")

	local transaction = service:getTransaction(REMOVAL_OPERATION)
	check(transaction.ok and transaction.value.status == TransactionTypes.Statuses.Committed, "part removal must commit through transaction boundary")
	check(transaction.value.relatedVehicleId == storedVehicle.uid and transaction.value.relatedPartId == targetPartId, "transaction evidence must link both exact entities")
	check(#transactionRecords == 2 and transactionRecords[1].status == "Pending" and transactionRecords[2].status == "Committed", "transaction sink must observe pending then committed")
	check(service:getCommittedWriteSet("op_40000000-0000-4000-8000-000000000099").code == ErrorCodes.NOT_FOUND, "unknown committed write set must fail closed")

	-- Exact retries are idempotent; changed intent under the same operation ID conflicts.
	local replay = service:removePart(removeRequest, storedVehicle, discoveredPart)
	check(replay.ok and replay.replayed, "exact stale part-removal retry must replay")
	check(replay.value.itemInstanceId == removed.value.itemInstanceId and replay.value.completedAt == removed.value.completedAt, "replay must return the original receipt")
	check(historyCount(ledger, "Vehicle", storedVehicle.uid) == 2 and historyCount(ledger, "Part", targetPartId) == 3, "replay must not duplicate either event")
	local changedSlot = copy(removeRequest)
	changedSlot.slotDefinitionId = otherInstalledPart.location.slotDefinitionId
	check(service:removePart(changedSlot, storedVehicle, discoveredPart).code == ErrorCodes.CONFLICT, "operation reuse with a changed slot must fail")
	local changedPartRequest = request(REMOVAL_OPERATION, recovery, otherInstalledPart)
	check(service:removePart(changedPartRequest, storedVehicle, otherInstalledPart).code == ErrorCodes.CONFLICT, "operation reuse with a changed part must fail")

	-- Requests accept intent only and reject client-authored authority, floats, matching state, prices, destinations, and non-finite users.
	local malformedLedger = createLedger(recovery)
	local malformedVehicle, malformedPart = prepareRecords(malformedLedger, recovery, targetPartId)
	local malformedService = PartRemovalService.new({ provenanceLedger = malformedLedger, contentRegistry = ContentRegistry, clock = function() return 120_100 end })
	for _, field in { "originalFloat", "matchingNumbers", "ownerUserId", "price", "value", "destinationDefinitionId" } do
		local injected = request(CHANGED_OPERATION, recovery, malformedPart)
		injected[field] = if field == "matchingNumbers" then true elseif field == "destinationDefinitionId" then "attacker_storage" else 1
		check(malformedService:removePart(injected, malformedVehicle, malformedPart).code == ErrorCodes.VALIDATION_FAILED, "client-authored " .. field .. " must be rejected")
	end
	local nanActor = request(CHANGED_OPERATION, recovery, malformedPart)
	nanActor.actorUserId = 0 / 0
	check(malformedService:removePart(nanActor, malformedVehicle, malformedPart).code == ErrorCodes.VALIDATION_FAILED, "NaN actor input must fail")
	local infiniteActor = request(CHANGED_OPERATION, recovery, malformedPart)
	infiniteActor.actorUserId = math.huge
	check(malformedService:removePart(infiniteActor, malformedVehicle, malformedPart).code == ErrorCodes.VALIDATION_FAILED, "infinite actor input must fail")
	local missingField = request(CHANGED_OPERATION, recovery, malformedPart)
	missingField.slotDefinitionId = nil
	check(malformedService:removePart(missingField, malformedVehicle, malformedPart).code == ErrorCodes.VALIDATION_FAILED, "incomplete removal intent must fail")
	local wrongRecord = copy(malformedPart)
	wrongRecord.uid = "part_40000000-0000-4000-8000-000000000098"
	check(malformedService:removePart(request(CHANGED_OPERATION, recovery, malformedPart), malformedVehicle, wrongRecord).code == ErrorCodes.VALIDATION_FAILED, "request and authoritative part identity must agree")
	check(malformedService:removePart(request(CHANGED_OPERATION, recovery, malformedPart), malformedVehicle, "not_a_record").code == ErrorCodes.VALIDATION_FAILED, "malformed authoritative part records must fail closed")

	-- Ownership, discovery, state, installation links, and persistent operation locks are enforced before mutation.
	local unauthorizedRequest = request(UNAUTHORIZED_OPERATION, recovery, malformedPart, OTHER_USER_ID)
	check(malformedService:removePart(unauthorizedRequest, malformedVehicle, malformedPart).code == ErrorCodes.UNAUTHORIZED, "non-owner actor must fail authorization")
	check(malformedService:getTransaction(UNAUTHORIZED_OPERATION).value.status == TransactionTypes.Statuses.Rejected, "unauthorized attempt must remain auditable")
	local invalidStateVehicle = copy(malformedVehicle)
	invalidStateVehicle.state = "InTransit"
	check(malformedService:removePart(request(STATE_OPERATION, recovery, malformedPart), invalidStateVehicle, malformedPart).code == ErrorCodes.INVALID_STATE, "in-transit vehicle must reject removal")
	local undiscoveredLedger = createLedger(recovery)
	local undiscoveredService = PartRemovalService.new({ provenanceLedger = undiscoveredLedger, contentRegistry = ContentRegistry, clock = function() return 120_100 end })
	local undiscoveredVehicle = copy(recovery.vehicleRecord)
	undiscoveredVehicle.state = "Stored"
	local undiscoveredPart = findPart(recovery, targetPartId)
	check(undiscoveredService:removePart(request(UNDISCOVERED_OPERATION, recovery, undiscoveredPart), undiscoveredVehicle, undiscoveredPart).code == ErrorCodes.INVALID_STATE, "undiscovered part must not be removable")
	local wrongSlot = request(LINK_OPERATION, recovery, malformedPart)
	wrongSlot.slotDefinitionId = "wrong_slot"
	check(malformedService:removePart(wrongSlot, malformedVehicle, malformedPart).code == ErrorCodes.CONFLICT, "wrong source slot must fail")
	local wrongLinkPart = copy(malformedPart)
	wrongLinkPart.location.vehicleId = "veh_40000000-0000-4000-8000-000000000098"
	check(malformedService:removePart(request(LINK_PART_OPERATION, recovery, wrongLinkPart), malformedVehicle, wrongLinkPart).code == ErrorCodes.CONFLICT, "part linked to another vehicle must fail")
	local lockedVehicle = copy(malformedVehicle)
	lockedVehicle.lockedByOperationId = REMOVAL_OPERATION
	check(malformedService:removePart(request(LOCK_OPERATION, recovery, malformedPart), lockedVehicle, malformedPart).code == ErrorCodes.CONFLICT, "another operation's vehicle lock must block removal")
	local lockedPart = copy(malformedPart)
	lockedPart.lockedByOperationId = REMOVAL_OPERATION
	check(malformedService:removePart(request(PART_LOCK_OPERATION, recovery, lockedPart), malformedVehicle, lockedPart).code == ErrorCodes.CONFLICT, "another operation's part lock must block removal")
	local fullHistoryVehicle = copy(malformedVehicle)
	for index = 1, PartRemovalConfig.MaximumRemovedPartHistory do
		table.insert(fullHistoryVehicle.removedPartHistory, {
			partId = malformedPart.uid,
			slotDefinitionId = malformedPart.location.slotDefinitionId,
			removedAt = 110_000 + index,
			operationId = string.format("op_42000000-0000-4000-8000-%012d", index),
		})
	end
	check(malformedService:removePart(request(CAPACITY_OPERATION, recovery, malformedPart), fullHistoryVehicle, malformedPart).code == ErrorCodes.INVALID_STATE, "bounded removal history must reject overflow")
	check(historyCount(malformedLedger, "Vehicle", malformedVehicle.uid) == 1 and historyCount(malformedLedger, "Part", malformedPart.uid) == 2, "all rejected state cases must leave both histories unchanged")

	-- Registered permanent collector identity cannot be replaced, even with otherwise valid in-range data.
	local tamperLedger = createLedger(recovery)
	local tamperVehicle, tamperPart = prepareRecords(tamperLedger, recovery, targetPartId)
	local tamperService = PartRemovalService.new({ provenanceLedger = tamperLedger, contentRegistry = ContentRegistry, clock = function() return 120_100 end })
	local definition = ContentRegistry.parts[tamperPart.definitionId]
	local changedFloatPart = copy(tamperPart)
	changedFloatPart.originalFloat = if tamperPart.originalFloat > definition.minFloat
		then (tamperPart.originalFloat + definition.minFloat) / 2
		else (tamperPart.originalFloat + definition.maxFloat) / 2
	check(changedFloatPart.originalFloat >= definition.minFloat and changedFloatPart.originalFloat <= definition.maxFloat, "tampered float fixture must remain in bounds")
	check(tamperService:removePart(request(FLOAT_TAMPER_OPERATION, recovery, changedFloatPart), tamperVehicle, changedFloatPart).code == ErrorCodes.CONFLICT, "registered OriginalFloat must be immutable")
	local changedMatchingPart = copy(tamperPart)
	changedMatchingPart.matchingNumbers = not changedMatchingPart.matchingNumbers
	check(tamperService:removePart(request(MATCH_TAMPER_OPERATION, recovery, changedMatchingPart), tamperVehicle, changedMatchingPart).code == ErrorCodes.CONFLICT, "registered matching-numbers truth must be immutable")
	local changedWearPart = copy(tamperPart)
	changedWearPart.wearSeed += 1
	check(tamperService:removePart(request(WEAR_TAMPER_OPERATION, recovery, changedWearPart), tamperVehicle, changedWearPart).code == ErrorCodes.CONFLICT, "registered wear identity must be immutable")
	check(historyCount(tamperLedger, "Vehicle", tamperVehicle.uid) == 1 and historyCount(tamperLedger, "Part", tamperPart.uid) == 2, "identity tampering must leave lineage untouched")

	-- A batch sink observes one frozen, valid two-record write set before either ledger commits.
	local batchLedger: any = nil
	local batchSinkCalls = 0
	local batchSawPreCommit = false
	local batchSawFrozen = false
	batchLedger = createLedger(recovery, {
		onAppendBatch = function(writeSet)
			batchSinkCalls += 1
			batchSawPreCommit = historyCount(batchLedger, "Vehicle", recovery.vehicleRecord.uid) == 1
				and historyCount(batchLedger, "Part", targetPartId) == 2
			batchSawFrozen = table.isfrozen(writeSet) and table.isfrozen(writeSet.events)
				and PartRemovalWriteSetValidator.validate(writeSet).ok
			return true
		end,
	})
	local batchVehicle, batchPart = prepareRecords(batchLedger, recovery, targetPartId)
	local batchService = PartRemovalService.new({ provenanceLedger = batchLedger, contentRegistry = ContentRegistry, clock = function() return 120_100 end })
	check(batchService:removePart(request(BATCH_OPERATION, recovery, batchPart), batchVehicle, batchPart).ok, "accepted atomic sink must allow removal")
	check(batchSinkCalls == 1 and batchSawPreCommit and batchSawFrozen, "batch sink must receive one frozen pre-commit write set")
	check(historyCount(batchLedger, "Vehicle", batchVehicle.uid) == 2 and historyCount(batchLedger, "Part", batchPart.uid) == 3, "accepted sink must commit both histories afterward")

	-- Sink failure, legacy single-event durability, capacity, and event collision remain atomic.
	local sinkLedger = createLedger(recovery, { onAppendBatch = function() error("simulated atomic sink outage") end })
	local sinkVehicle, sinkPart = prepareRecords(sinkLedger, recovery, targetPartId)
	local sinkService = PartRemovalService.new({ provenanceLedger = sinkLedger, contentRegistry = ContentRegistry, clock = function() return 120_100 end })
	check(sinkService:removePart(request(SINK_OPERATION, recovery, sinkPart), sinkVehicle, sinkPart).code == ErrorCodes.PERSISTENCE_UNAVAILABLE, "batch sink outage must fail explicitly")
	check(historyCount(sinkLedger, "Vehicle", sinkVehicle.uid) == 1 and historyCount(sinkLedger, "Part", sinkPart.uid) == 2, "sink outage must commit neither history")
	check(sinkService:getTransaction(SINK_OPERATION).value.status == TransactionTypes.Statuses.Failed, "sink outage transaction must be marked failed")
	check(sinkService:getCommittedWriteSet(SINK_OPERATION).code == ErrorCodes.NOT_FOUND, "failed removal must expose no committed write set")

	local legacyLedger = createLedger(recovery, { onAppend = function() return true end })
	local legacyVehicle, legacyPart = prepareRecords(legacyLedger, recovery, targetPartId)
	local legacyService = PartRemovalService.new({ provenanceLedger = legacyLedger, contentRegistry = ContentRegistry, clock = function() return 120_100 end })
	check(legacyService:removePart(request(LEGACY_SINK_OPERATION, recovery, legacyPart), legacyVehicle, legacyPart).code == ErrorCodes.PERSISTENCE_UNAVAILABLE, "single-event sink cannot claim atomic removal durability")
	check(historyCount(legacyLedger, "Vehicle", legacyVehicle.uid) == 1 and historyCount(legacyLedger, "Part", legacyPart.uid) == 2, "legacy sink rejection must commit neither history")

	local collisionCalls = 0
	local collisionLedger = createLedger(recovery, {
		eventIdFactory = function()
			collisionCalls += 1
			if collisionCalls == 1 then return "history_40000000-0000-4000-8000-000000000098" end
			return COLLISION_EVENT_ID
		end,
	})
	local collisionVehicle, collisionPart = prepareRecords(collisionLedger, recovery, targetPartId)
	local collisionService = PartRemovalService.new({ provenanceLedger = collisionLedger, contentRegistry = ContentRegistry, clock = function() return 120_100 end })
	check(collisionService:removePart(request(COLLISION_OPERATION, recovery, collisionPart), collisionVehicle, collisionPart).code == ErrorCodes.CONFLICT, "within-removal duplicate event ID must fail")
	check(historyCount(collisionLedger, "Vehicle", collisionVehicle.uid) == 1 and historyCount(collisionLedger, "Part", collisionPart.uid) == 2, "event collision must commit neither history")

	local capacityLedger = createLedger(recovery, { maxEventsPerEntity = 2 })
	local capacityVehicle, capacityPart = prepareRecords(capacityLedger, recovery, targetPartId)
	local capacityService = PartRemovalService.new({ provenanceLedger = capacityLedger, contentRegistry = ContentRegistry, clock = function() return 120_100 end })
	check(capacityService:removePart(request(CAPACITY_OPERATION, recovery, capacityPart), capacityVehicle, capacityPart).code == ErrorCodes.INVALID_STATE, "part ledger capacity must reject complete removal")
	check(historyCount(capacityLedger, "Vehicle", capacityVehicle.uid) == 1 and historyCount(capacityLedger, "Part", capacityPart.uid) == 2, "capacity rejection must remain atomic")

	-- In-process entity locks reject reentrant conflicts and release after the atomic operation.
	local reentrantService: any = nil
	local reentrantOutcome: any = nil
	local reentrantSinkCalls = 0
	local reentrantVehicle: any = nil
	local reentrantPart: any = nil
	local reentrantLedger = createLedger(recovery, {
		onAppendBatch = function()
			reentrantSinkCalls += 1
			if reentrantSinkCalls == 1 then
				reentrantOutcome = reentrantService:removePart(request(REENTRANT_OPERATION, recovery, reentrantPart), reentrantVehicle, reentrantPart)
			end
			return true
		end,
	})
	reentrantVehicle, reentrantPart = prepareRecords(reentrantLedger, recovery, targetPartId)
	reentrantService = PartRemovalService.new({ provenanceLedger = reentrantLedger, contentRegistry = ContentRegistry, clock = function() return 120_100 end })
	local outerRemoval = reentrantService:removePart(request(BATCH_OPERATION, recovery, reentrantPart), reentrantVehicle, reentrantPart)
	check(outerRemoval.ok and reentrantOutcome.code == ErrorCodes.CONFLICT, "reentrant operation on locked entities must conflict")
	local secondOriginalPart = anotherPart(recovery, targetPartId)
	local secondDiscovered = reentrantLedger:append(secondOriginalPart, discoveryInput(SECOND_DISCOVERY_OPERATION))
	check(secondDiscovered.ok, "second installed part must be discoverable after first removal")
	local firstWriteSet = reentrantService:getCommittedWriteSet(BATCH_OPERATION).value
	local secondRemoval = reentrantService:removePart(request(SECOND_REMOVAL_OPERATION, recovery, secondDiscovered.value.record), firstWriteSet.vehicleRecord, secondDiscovered.value.record)
	check(secondRemoval.ok, "entity locks must release so a later exact part can move")
	check(reentrantSinkCalls == 2, "each successful removal must produce one atomic sink batch")

	-- Standalone output validators fail closed on injection, detachment, duplicate events, and invalid receipts.
	local injectedWriteSet = copy(committed.value)
	injectedWriteSet.clientPrice = 1
	check(not PartRemovalWriteSetValidator.validate(injectedWriteSet).ok, "write set must reject unknown economic fields")
	local detachedWriteSet = copy(committed.value)
	detachedWriteSet.partRecord.location.state = PartRecordTypes.LocationStates.Installed
	detachedWriteSet.partRecord.location.vehicleId = storedVehicle.uid
	detachedWriteSet.partRecord.location.slotDefinitionId = discoveredPart.location.slotDefinitionId
	check(not PartRemovalWriteSetValidator.validate(detachedWriteSet).ok, "write set must reject a part in two locations")
	local missingHistoryWriteSet = copy(committed.value)
	table.remove(missingHistoryWriteSet.vehicleRecord.removedPartHistory)
	check(not PartRemovalWriteSetValidator.validate(missingHistoryWriteSet).ok, "write set must require exact vehicle removal evidence")
	local duplicateEventWriteSet = copy(committed.value)
	duplicateEventWriteSet.events[2] = copy(duplicateEventWriteSet.events[1])
	check(not PartRemovalWriteSetValidator.validate(duplicateEventWriteSet).ok, "write set must reject duplicated entity events")
	local injectedReceipt = copy(removed.value)
	injectedReceipt.originalFloat = originalPart.originalFloat
	check(not PartRemovalReceiptValidator.validate(injectedReceipt).ok, "receipt must reject hidden identity injection")
	local forgedDestinationReceipt = copy(removed.value)
	forgedDestinationReceipt.destinationDefinitionId = "attacker_storage"
	check(not PartRemovalReceiptValidator.validate(forgedDestinationReceipt).ok, "receipt must reject client-selected destination")
	local negativeCountReceipt = copy(removed.value)
	negativeCountReceipt.remainingInstalledPartCount = -1
	check(not PartRemovalReceiptValidator.validate(negativeCountReceipt).ok, "receipt must reject impossible counts")

	check(ProvenanceLedgerService.removeEvent == nil and ProvenanceLedgerService.updateEvent == nil, "part-removal lineage must remain append-only")
	return checks
end

return table.freeze(PartRemovalFoundationTest)
