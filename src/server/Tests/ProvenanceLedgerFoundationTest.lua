--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local BuildConfig = require(Shared.Config.BuildConfig)
local FeatureFlags = require(Shared.Config.FeatureFlags)
local ProvenanceConfig = require(Shared.Config.ProvenanceConfig)
local ContentRegistry = require(Shared.Definitions.ContentRegistry)
local ProvenanceTypes = require(Shared.Types.ProvenanceTypes)
local ErrorCodes = require(Shared.Util.ErrorCodes)
local Id = require(Shared.Util.Id)
local ProvenanceEventValidator = require(Shared.Validation.ProvenanceEventValidator)
local RecoveryResultValidator = require(Shared.Validation.RecoveryResultValidator)
local WreckPoolRegistry = require(script.Parent.Parent.Definitions.WreckPoolRegistry)
local ProvenanceLedgerService = require(script.Parent.Parent.Services.ProvenanceLedgerService)
local RecoveryGenerationService = require(script.Parent.Parent.Services.RecoveryGenerationService)
local SalvageGuaranteeService = require(script.Parent.Parent.Services.SalvageGuaranteeService)

local ProvenanceLedgerFoundationTest = {}

local OPERATION_GENESIS = "op_10000000-0000-4000-8000-000000000001"
local OPERATION_DISCOVER = "op_10000000-0000-4000-8000-000000000002"
local OPERATION_TRANSFER = "op_10000000-0000-4000-8000-000000000003"
local OPERATION_SECOND = "op_10000000-0000-4000-8000-000000000004"
local OPERATION_THIRD = "op_10000000-0000-4000-8000-000000000005"
local OPERATION_TAMPER = "op_10000000-0000-4000-8000-000000000006"
local COLLISION_EVENT_ID = "history_10000000-0000-4000-8000-000000000099"
local LOOSE_VEHICLE_ID = "veh_10000000-0000-4000-8000-000000000096"
local LOOSE_HISTORY_ID = "history_10000000-0000-4000-8000-000000000096"

local function copy(value: any): any
	if type(value) ~= "table" then return value end
	local result = {}
	for key, child in value do result[copy(key)] = copy(child) end
	return result
end

local function generatedRecovery()
	for seed = 1, 100 do
		local generated = RecoveryGenerationService.generate(WreckPoolRegistry.byId.municipal_tow_load, {
			operationId = OPERATION_GENESIS,
			playerUserId = 123,
			seed = seed,
			timestamp = 70_000,
			guaranteeState = SalvageGuaranteeService.createState(),
		}, ContentRegistry)
		if generated.ok and #generated.value.partRecords >= 2 then return generated.value end
	end
	error("provenance fixture must generate at least two parts", 2)
end

local function discoveryInput(operationId: string, discoveryDefinitionId: string?)
	return {
		operationId = operationId,
		eventDefinitionId = ProvenanceTypes.EventDefinitionIds.Discovered,
		actorUserId = 123,
		expectedOwnerUserId = 123,
		discoveryDefinitionId = discoveryDefinitionId or "inspection_walkaround",
	}
end

function ProvenanceLedgerFoundationTest.run(): number
	local checks = 0
	local function check(condition: boolean, message: string)
		if not condition then error(message, 2) end
		checks += 1
	end

	check(BuildConfig.BuildVersion == "0.4.2-provenance-ledger-foundation"
		or BuildConfig.BuildVersion == "0.4.3-atomic-custody-foundation"
		or BuildConfig.BuildVersion == "0.4.4-part-removal-foundation"
		or BuildConfig.BuildVersion == "0.5.1-recovery-discovery-integration"
		or BuildConfig.BuildVersion == "0.5.2-recovery-discovery-part-removal"
		or BuildConfig.BuildVersion == "0.5.3-crane-recovery-loop-adapter", "provenance build must remain on an approved descendant")
	check(BuildConfig.FeatureFlagVersion >= 6 and FeatureFlags.ProvenanceInfrastructure, "provenance infrastructure must remain versioned and enabled")
	check((not FeatureFlags.RemoteEndpoints or (BuildConfig.Phase == 3 and FeatureFlags.CraneRecoveryVerticalSlice))
		and not FeatureFlags.Persistence and not FeatureFlags.EconomyMutations, "only the reviewed Phase 3 remotes may coexist; persistence and economy mutations remain disabled")
	check(ProvenanceConfig.Version == 1 and ProvenanceConfig.MaxEventsPerEntity == 64, "provenance bounds must be configured")
	check(ProvenanceTypes.entityTypeForId("veh_10000000-0000-4000-8000-000000000001") == "Vehicle", "vehicle identity must classify")
	check(ProvenanceTypes.entityTypeForId("part_10000000-0000-4000-8000-000000000001") == "Part", "part identity must classify")
	check(ProvenanceTypes.entityTypeForId("history_10000000-0000-4000-8000-000000000001") == nil, "unrelated identity must not classify")

	-- Generated recoveries now contain complete genesis event bodies for every referenced history ID.
	local recovery = generatedRecovery()
	check(recovery.schemaVersion == 2, "recovery result schema must include lineage")
	check(RecoveryResultValidator.validate(recovery).ok, "generated recovery with genesis lineage must validate")
	check(#recovery.provenanceEvents == #recovery.partRecords + 1, "every generated entity must have one genesis event")
	check(#recovery.vehicleRecord.provenance.historyEventIds == 1, "vehicle genesis reference must be present")
	for _, partRecord in recovery.partRecords do
		check(#partRecord.provenance.historyEventIds == 1, "part genesis reference must be present")
	end
	local generatedAgain = generatedRecovery()
	check(generatedAgain.vehicleRecord.provenance.historyEventIds[1] == recovery.vehicleRecord.provenance.historyEventIds[1], "vehicle genesis ID must reproduce deterministically")
	check(generatedAgain.partRecords[1].provenance.historyEventIds[1] == recovery.partRecords[1].provenance.historyEventIds[1], "part genesis ID must reproduce deterministically")
	local vehicleGenesis = recovery.provenanceEvents[1]
	check(ProvenanceEventValidator.validate(vehicleGenesis).ok, "vehicle genesis event must validate")
	check(vehicleGenesis.eventId == recovery.vehicleRecord.provenance.historyEventIds[1], "vehicle record must reference its event body")
	check(vehicleGenesis.operationId == recovery.auditId and vehicleGenesis.ownerUserIdAfter == 123, "genesis audit and owner must be authoritative")
	check(vehicleGenesis.context.sourceDefinitionId == recovery.poolId, "genesis must record its recovery source")
	check(vehicleGenesis.context.sourceRegionDefinitionId == recovery.vehicleRecord.acquisition.sourceRegionDefinitionId, "vehicle genesis must record source region")
	check(table.isfrozen(vehicleGenesis) and table.isfrozen(vehicleGenesis.context), "generated provenance events must be recursively frozen")

	local injectedField = copy(vehicleGenesis)
	injectedField.clientPrice = 1
	check(not ProvenanceEventValidator.validate(injectedField).ok, "unknown event fields must fail closed")
	local badSequence = copy(vehicleGenesis)
	badSequence.sequence = 2
	check(not ProvenanceEventValidator.validate(badSequence).ok, "genesis sequence cannot be forged")
	local badOwner = copy(vehicleGenesis)
	badOwner.actorUserId = 456
	check(not ProvenanceEventValidator.validate(badOwner).ok, "genesis actor must match authoritative owner")
	local badContext = copy(vehicleGenesis)
	badContext.context.discoveryDefinitionId = "inspection_walkaround"
	check(not ProvenanceEventValidator.validate(badContext).ok, "genesis cannot contain discovery context")
	local badTimestamp = copy(vehicleGenesis)
	badTimestamp.recordedAt -= 1
	check(not ProvenanceEventValidator.validate(badTimestamp).ok, "recorded time cannot predate occurrence")
	local missingEvent = copy(recovery)
	table.remove(missingEvent.provenanceEvents)
	check(not RecoveryResultValidator.validate(missingEvent).ok, "missing genesis event bodies must invalidate recovery")
	local detachedReference = copy(recovery)
	detachedReference.vehicleRecord.provenance.historyEventIds[1] = COLLISION_EVENT_ID
	check(not RecoveryResultValidator.validate(detachedReference).ok, "dangling record history references must fail")
	local badRelatedVehicle = copy(recovery)
	badRelatedVehicle.provenanceEvents[2].context.relatedVehicleId = "veh_10000000-0000-4000-8000-000000000098"
	check(not RecoveryResultValidator.validate(badRelatedVehicle).ok, "part genesis must link to its generated vehicle")

	-- Registration is atomic, idempotent, indexed, and returns immutable snapshots.
	local now = 70_010
	local eventNumber = 10
	local ledger = ProvenanceLedgerService.new({
		clock = function() return now end,
		eventIdFactory = function()
			eventNumber += 1
			return string.format("history_20000000-0000-4000-8000-%012d", eventNumber)
		end,
	})
	local registered = ledger:registerRecovery(recovery)
	check(registered.ok and registered.value.entityCount == #recovery.partRecords + 1, "complete recovery lineage must register")
	check(registered.value.registeredEntityCount == registered.value.entityCount, "initial registration must add every entity")
	local registrationReplay = ledger:registerRecovery(recovery)
	check(registrationReplay.ok and registrationReplay.replayed and registrationReplay.value.registeredEntityCount == 0, "identical registration must replay")
	local genesisHistory = ledger:getHistory(ProvenanceTypes.EntityTypes.Vehicle, recovery.vehicleRecord.uid)
	check(genesisHistory.ok and #genesisHistory.value == 1, "registered vehicle history must be queryable")
	check(ledger:getCurrentOwner("Vehicle", recovery.vehicleRecord.uid).value == 123, "registered owner must match record")
	check(ledger:getEvent(vehicleGenesis.eventId).value.entityId == recovery.vehicleRecord.uid, "event index must resolve genesis")
	check(ledger:getEvent("history_10000000-0000-4000-8000-000000000097").code == ErrorCodes.NOT_FOUND, "unknown event must fail")
	check(ledger:getHistory("Vehicle", recovery.partRecords[1].uid).code == ErrorCodes.VALIDATION_FAILED, "entity type and ID prefix must agree")
	local mutateHistory = pcall(function() genesisHistory.value[1].context.sourceDefinitionId = "tampered_source" end)
	check(not mutateHistory, "history returned to callers must be immutable")

	-- Discovery append is server-timestamped, record-synchronized, and exactly replay-safe.
	local discovered = ledger:append(recovery.vehicleRecord, discoveryInput(OPERATION_DISCOVER))
	check(discovered.ok and discovered.value.event.sequence == 2, "authorized discovery must append sequence two")
	check(discovered.value.event.previousEventId == vehicleGenesis.eventId, "appended event must chain to genesis")
	check(discovered.value.event.occurredAt == now and discovered.value.event.recordedAt == now, "ledger clock must own timestamps")
	check(discovered.value.record.provenance.originalDiscovererUserId == 123, "vehicle discovery must record original discoverer")
	check(discovered.value.record.provenance.discoveredAt == now, "vehicle discovery must update its record projection")
	check(#recovery.vehicleRecord.provenance.historyEventIds == 1, "append must not mutate caller record")
	check(table.isfrozen(discovered.value.event) and table.isfrozen(discovered.value.record), "append output must be recursively frozen")
	local replay = ledger:append(recovery.vehicleRecord, discoveryInput(OPERATION_DISCOVER))
	check(replay.ok and replay.replayed and replay.value.event.eventId == discovered.value.event.eventId, "stale exact retry must return the committed outcome")
	local reusedOperation = discoveryInput(OPERATION_DISCOVER, "inspection_source_research")
	check(ledger:append(recovery.vehicleRecord, reusedOperation).code == ErrorCodes.CONFLICT, "operation reuse with changed discovery payload must fail")
	local duplicateDiscovery = ledger:append(discovered.value.record, discoveryInput(OPERATION_SECOND))
	check(duplicateDiscovery.code == ErrorCodes.INVALID_STATE, "an entity cannot be originally discovered twice")
	local unknownInput = discoveryInput(OPERATION_SECOND)
	unknownInput.clientValue = 999999
	check(ledger:append(discovered.value.record, unknownInput).code == ErrorCodes.VALIDATION_FAILED, "unknown client-like append fields must fail")

	-- Attached-component custody cannot split; a component-free vehicle may transfer idempotently.
	now += 1
	local installedVehicleTransfer = ledger:append(discovered.value.record, {
		operationId = OPERATION_TRANSFER,
		eventDefinitionId = ProvenanceTypes.EventDefinitionIds.OwnershipTransferred,
		actorUserId = 123,
		expectedOwnerUserId = 123,
		newOwnerUserId = 456,
	})
	check(installedVehicleTransfer.code == ErrorCodes.INVALID_STATE, "vehicle with installed parts must use a future atomic bundle transfer")
	check(ledger:getCurrentOwner("Vehicle", recovery.vehicleRecord.uid).value == 123, "rejected vehicle bundle transfer must preserve owner")
	local installedVehicleHistory = ledger:getHistory("Vehicle", recovery.vehicleRecord.uid)
	check(installedVehicleHistory.ok and #installedVehicleHistory.value == 2, "rejected vehicle transfer must not append history")

	local looseVehicle = copy(recovery.vehicleRecord)
	looseVehicle.uid = LOOSE_VEHICLE_ID
	looseVehicle.installedPartIds = {}
	looseVehicle.provenance.historyEventIds = { LOOSE_HISTORY_ID }
	local looseGenesis = copy(vehicleGenesis)
	looseGenesis.eventId = LOOSE_HISTORY_ID
	looseGenesis.entityId = LOOSE_VEHICLE_ID
	check(ProvenanceEventValidator.validate(looseGenesis).ok, "component-free vehicle genesis fixture must validate")
	check(ledger:registerRecord(looseVehicle, { looseGenesis }).ok, "component-free vehicle must register independently")
	local looseDiscovered = ledger:append(looseVehicle, discoveryInput(OPERATION_DISCOVER))
	check(looseDiscovered.ok, "component-free vehicle must support provenance discovery")
	local transferred = ledger:append(looseDiscovered.value.record, {
		operationId = OPERATION_TRANSFER,
		eventDefinitionId = ProvenanceTypes.EventDefinitionIds.OwnershipTransferred,
		actorUserId = 123,
		expectedOwnerUserId = 123,
		newOwnerUserId = 456,
	})
	check(transferred.ok and transferred.value.record.ownerUserId == 456, "authorized vehicle ownership transfer must project")
	check(transferred.value.record.marketData.previousOwnerCount == 1, "ownership transfer must increment custody count once")
	check(transferred.value.event.ownerUserIdBefore == 123 and transferred.value.event.ownerUserIdAfter == 456, "transfer event must preserve both owners")
	check(ledger:getCurrentOwner("Vehicle", LOOSE_VEHICLE_ID).value == 456, "ledger owner must advance after transfer")
	local transferReplay = ledger:append(looseDiscovered.value.record, {
		operationId = OPERATION_TRANSFER,
		eventDefinitionId = ProvenanceTypes.EventDefinitionIds.OwnershipTransferred,
		actorUserId = 123,
		expectedOwnerUserId = 123,
		newOwnerUserId = 456,
	})
	check(transferReplay.ok and transferReplay.replayed and transferReplay.value.record.marketData.previousOwnerCount == 1, "transfer replay must not duplicate custody")
	check(ledger:append(looseDiscovered.value.record, {
		operationId = OPERATION_SECOND,
		eventDefinitionId = ProvenanceTypes.EventDefinitionIds.OwnershipTransferred,
		actorUserId = 123,
		expectedOwnerUserId = 123,
		newOwnerUserId = 789,
	}).code == ErrorCodes.CONFLICT, "stale record and owner must not transfer")
	check(ledger:append(transferred.value.record, {
		operationId = OPERATION_SECOND,
		eventDefinitionId = ProvenanceTypes.EventDefinitionIds.OwnershipTransferred,
		actorUserId = 789,
		expectedOwnerUserId = 456,
		newOwnerUserId = 789,
	}).code == ErrorCodes.UNAUTHORIZED, "non-owner actor must not transfer")
	local vehicleHistory = ledger:getHistory("Vehicle", LOOSE_VEHICLE_ID)
	check(vehicleHistory.ok and #vehicleHistory.value == 3, "vehicle ledger must retain all committed events")
	check(ProvenanceEventValidator.validateChain(vehicleHistory.value, "Vehicle", LOOSE_VEHICLE_ID).value.ownerUserId == 456, "complete chain must resolve current owner")

	-- Part discovery preserves collector identity; installed parts cannot transfer independently.
	local partRecord = recovery.partRecords[1]
	local originalFloat = partRecord.originalFloat
	local tamperedPart = copy(partRecord)
	local partDefinition = ContentRegistry.parts[tamperedPart.definitionId]
	tamperedPart.originalFloat = if tamperedPart.originalFloat > partDefinition.minFloat
		then (tamperedPart.originalFloat + partDefinition.minFloat) / 2
		else (tamperedPart.originalFloat + partDefinition.maxFloat) / 2
	check(ledger:append(tamperedPart, discoveryInput(OPERATION_TAMPER, "inspection_collector_measurement")).code == ErrorCodes.CONFLICT, "registered permanent part identity cannot be replaced before append")
	local partDiscovered = ledger:append(partRecord, discoveryInput(OPERATION_SECOND, "inspection_collector_measurement"))
	check(partDiscovered.ok and partDiscovered.value.record.originalFloat == originalFloat, "part discovery must preserve exact permanent float")
	check(partDiscovered.value.record.discovery.originalDiscovererUserId == 123, "part discovery must record original discoverer")
	local installedTransfer = ledger:append(partDiscovered.value.record, {
		operationId = OPERATION_THIRD,
		eventDefinitionId = ProvenanceTypes.EventDefinitionIds.OwnershipTransferred,
		actorUserId = 123,
		expectedOwnerUserId = 123,
		newOwnerUserId = 456,
	})
	check(installedTransfer.code == ErrorCodes.INVALID_STATE, "installed part cannot transfer independently from its vehicle")
	check(ledger:getCurrentOwner("Part", partRecord.uid).value == 123, "rejected part transfer must preserve owner")

	-- Capacity, sink failure, and event-ID collision fail before ledger mutation.
	local capacityLedger = ProvenanceLedgerService.new({ maxEventsPerEntity = 1 })
	check(capacityLedger:registerRecovery(recovery).ok, "bounded ledger must accept genesis")
	check(capacityLedger:append(recovery.vehicleRecord, discoveryInput(OPERATION_DISCOVER)).code == ErrorCodes.INVALID_STATE, "bounded ledger must reject overflow")
	check(#capacityLedger:getHistory("Vehicle", recovery.vehicleRecord.uid).value == 1, "overflow rejection must not mutate history")
	local sinkLedger = ProvenanceLedgerService.new({
		clock = function() return 80_000 end,
		onAppend = function() error("simulated sink outage") end,
	})
	check(sinkLedger:registerRecovery(recovery).ok, "sink fixture must register")
	check(sinkLedger:append(recovery.vehicleRecord, discoveryInput(OPERATION_DISCOVER)).code == ErrorCodes.PERSISTENCE_UNAVAILABLE, "sink outage must fail explicitly")
	check(#sinkLedger:getHistory("Vehicle", recovery.vehicleRecord.uid).value == 1, "sink outage must not commit memory state")
	local collisionLedger = ProvenanceLedgerService.new({
		clock = function() return 80_000 end,
		eventIdFactory = function() return COLLISION_EVENT_ID end,
	})
	check(collisionLedger:registerRecovery(recovery).ok, "collision fixture must register")
	check(collisionLedger:append(recovery.vehicleRecord, discoveryInput(OPERATION_DISCOVER)).ok, "first generated event ID must commit")
	check(collisionLedger:append(recovery.partRecords[2], discoveryInput(OPERATION_SECOND)).code == ErrorCodes.CONFLICT, "event IDs must remain globally unique")
	check(#collisionLedger:getHistory("Part", recovery.partRecords[2].uid).value == 1, "event collision must not mutate second entity")

	check(ProvenanceLedgerService.removeEvent == nil and ProvenanceLedgerService.updateEvent == nil, "ledger must expose no event rewrite or deletion API")
	check(Id.isUniqueId(COLLISION_EVENT_ID, "history"), "test history IDs must satisfy production convention")
	return checks
end

return table.freeze(ProvenanceLedgerFoundationTest)
