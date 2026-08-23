--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local ProvenanceConfig = require(Shared.Config.ProvenanceConfig)
local CustodyConfig = require(Shared.Config.CustodyConfig)
local PartRemovalConfig = require(Shared.Config.PartRemovalConfig)
local PartRecordTypes = require(Shared.Types.PartRecordTypes)
local ProvenanceTypes = require(Shared.Types.ProvenanceTypes)
local CustodyWriteSetTypes = require(Shared.Types.CustodyWriteSetTypes)
local DiscoveryWriteSetTypes = require(Shared.Types.DiscoveryWriteSetTypes)
local PartRemovalTypes = require(Shared.Types.PartRemovalTypes)
local DeepFreeze = require(Shared.Util.DeepFreeze)
local ErrorCodes = require(Shared.Util.ErrorCodes)
local Id = require(Shared.Util.Id)
local Result = require(Shared.Util.Result)
local ValueValidator = require(Shared.Validation.ValueValidator)
local PartRecordValidator = require(Shared.Validation.PartRecordValidator)
local CustodyWriteSetValidator = require(Shared.Validation.CustodyWriteSetValidator)
local DiscoveryWriteSetValidator = require(Shared.Validation.DiscoveryWriteSetValidator)
local PartRemovalWriteSetValidator = require(Shared.Validation.PartRemovalWriteSetValidator)
local ProvenanceEventValidator = require(Shared.Validation.ProvenanceEventValidator)
local RecoveryResultValidator = require(Shared.Validation.RecoveryResultValidator)
local VehicleRecordValidator = require(Shared.Validation.VehicleRecordValidator)
local IdService = require(script.Parent.IdService)

local ProvenanceLedgerService = {}
ProvenanceLedgerService.__index = ProvenanceLedgerService

local APPEND_KEYS = {
	operationId = true,
	eventDefinitionId = true,
	actorUserId = true,
	expectedOwnerUserId = true,
	newOwnerUserId = true,
	discoveryDefinitionId = true,
	relatedVehicleId = true,
	relatedPartId = true,
	slotDefinitionId = true,
	destinationDefinitionId = true,
}

local function copy(value: any): any
	if type(value) ~= "table" then return value end
	local result = {}
	for key, child in value do result[copy(key)] = copy(child) end
	return result
end

local function canonical(value: any): string
	local valueType = type(value)
	if valueType == "nil" then return "n" end
	if valueType == "boolean" then return if value then "b1" else "b0" end
	if valueType == "number" then return "d" .. string.format("%.17g", value) end
	if valueType == "string" then return "s" .. tostring(#value) .. ":" .. value end
	if valueType ~= "table" then return "unsupported" end
	local keys = {}
	for key in value do table.insert(keys, key) end
	table.sort(keys, function(first, second) return tostring(first) < tostring(second) end)
	local fragments = { "t{" }
	for _, key in keys do
		table.insert(fragments, canonical(key))
		table.insert(fragments, canonical(value[key]))
	end
	table.insert(fragments, "}")
	return table.concat(fragments)
end

local function hasOnlyKeys(value: any, allowed: {[string]: boolean}): boolean
	if type(value) ~= "table" then return false end
	for key in value do
		if type(key) ~= "string" or not allowed[key] then return false end
	end
	return true
end

local function positiveUserId(value: any): boolean
	return ValueValidator.isNonNegativeInteger(value) and value > 0
end

local function validEntityIdentity(entityType: any, entityId: any): boolean
	if entityType == ProvenanceTypes.EntityTypes.Vehicle then return Id.isUniqueId(entityId, "veh") end
	if entityType == ProvenanceTypes.EntityTypes.Part then return Id.isUniqueId(entityId, "part") end
	return false
end

local function entityKey(entityType: string, entityId: string): string
	return entityType .. ":" .. entityId
end

local function recordIdentity(record: any)
	local entityType = ProvenanceTypes.entityTypeForId(record and record.uid)
	if entityType == ProvenanceTypes.EntityTypes.Vehicle then
		local validation = VehicleRecordValidator.validate(record)
		if not validation.ok then return validation end
		return Result.ok({
			entityType = entityType,
			entityId = record.uid,
			ownerUserId = record.ownerUserId,
			historyEventIds = record.provenance.historyEventIds,
		})
	elseif entityType == ProvenanceTypes.EntityTypes.Part then
		local validation = PartRecordValidator.validate(record)
		if not validation.ok then return validation end
		return Result.ok({
			entityType = entityType,
			entityId = record.uid,
			ownerUserId = record.location.ownerUserId,
			historyEventIds = record.provenance.historyEventIds,
		})
	end
	return Result.err(ErrorCodes.VALIDATION_FAILED, "error.provenance.record_identity")
end

local function immutableRecordFingerprint(record: any, entityType: string): string
	if entityType == ProvenanceTypes.EntityTypes.Vehicle then
		return canonical({
			uid = record.uid,
			definitionId = record.definitionId,
			contentVersion = record.contentVersion,
			generationSeed = record.generationSeed,
			vehicleHistorySeed = record.vehicleHistorySeed,
			vehicleSerial = record.vehicleSerial,
			createdAt = record.createdAt,
		})
	end
	return canonical({
		uid = record.uid,
		definitionId = record.definitionId,
		contentVersion = record.contentVersion,
		categoryDefinitionId = record.categoryDefinitionId,
		originalFloat = record.originalFloat,
		wearSeed = record.wearSeed,
		wearPatternSeed = record.wearPatternSeed,
		originalityType = record.originalityType,
		matchingNumbers = record.matchingNumbers,
		originalVehicleId = record.originalVehicleId,
		originalVehicleSerial = record.originalVehicleSerial,
		createdAt = record.createdAt,
	})
end

local function historyIdsMatch(first: {string}, second: {string}): boolean
	if #first ~= #second then return false end
	for index, value in first do
		if second[index] ~= value then return false end
	end
	return true
end

local function eventsForRecord(events: {any}, entityType: string, entityId: string): {any}
	local result = {}
	for _, event in events do
		if event.entityType == entityType and event.entityId == entityId then table.insert(result, event) end
	end
	table.sort(result, function(first, second) return first.sequence < second.sequence end)
	return result
end

local function success(value: any, replayed: boolean?)
	local result = Result.ok(DeepFreeze.copy(value))
	if replayed then result.replayed = true end
	return result
end

function ProvenanceLedgerService.new(options: any?)
	local requestedMaximum = options and options.maxEventsPerEntity or ProvenanceConfig.MaxEventsPerEntity
	assert(ValueValidator.isNonNegativeInteger(requestedMaximum)
		and requestedMaximum >= 1
		and requestedMaximum <= ProvenanceConfig.MaxEventsPerEntity, "valid maxEventsPerEntity required")
	local self = setmetatable({}, ProvenanceLedgerService)
	self._maxEventsPerEntity = requestedMaximum
	self._clock = options and options.clock or os.time
	self._eventIdFactory = options and options.eventIdFactory or IdService.newHistoryEventId
	self._onAppend = options and options.onAppend or nil
	self._onAppendBatch = options and options.onAppendBatch or nil
	self._entities = {}
	self._eventsById = {}
	self._operations = {}
	return self
end

function ProvenanceLedgerService:_prepareRegistration(record: any, events: {any})
	local identity = recordIdentity(record)
	if not identity.ok then return identity end
	local chain = ProvenanceEventValidator.validateChain(events, identity.value.entityType, identity.value.entityId)
	if not chain.ok then return chain end
	if #events > self._maxEventsPerEntity
		or chain.value.ownerUserId ~= identity.value.ownerUserId then
		return Result.err(ErrorCodes.INVALID_STATE, "error.provenance.registration_owner")
	end
	local eventIds = {}
	for _, event in events do table.insert(eventIds, event.eventId) end
	if not historyIdsMatch(identity.value.historyEventIds, eventIds) then
		return Result.err(ErrorCodes.CONFLICT, "error.provenance.registration_history")
	end

	local key = entityKey(identity.value.entityType, identity.value.entityId)
	local registrationFingerprint = canonical({
		ownerUserId = identity.value.ownerUserId,
		historyEventIds = eventIds,
		events = events,
		immutableRecordFingerprint = immutableRecordFingerprint(record, identity.value.entityType),
	})
	local existing = self._entities[key]
	if existing ~= nil then
		if existing.registrationFingerprints[registrationFingerprint] then
			return Result.ok({ existing = true, key = key, state = existing })
		end
		return Result.err(ErrorCodes.CONFLICT, "error.provenance.registration_conflict")
	end
	for _, event in events do
		local indexed = self._eventsById[event.eventId]
		if indexed ~= nil and canonical(indexed) ~= canonical(event) then
			return Result.err(ErrorCodes.CONFLICT, "error.provenance.event_id_collision")
		elseif indexed ~= nil then
			return Result.err(ErrorCodes.CONFLICT, "error.provenance.orphaned_event")
		end
	end
	return Result.ok({
		existing = false,
		key = key,
		state = {
			entityType = identity.value.entityType,
			entityId = identity.value.entityId,
			ownerUserId = identity.value.ownerUserId,
			events = copy(events),
			historyEventIds = eventIds,
			registrationFingerprints = { [registrationFingerprint] = true },
			immutableRecordFingerprint = immutableRecordFingerprint(record, identity.value.entityType),
		},
	})
end

function ProvenanceLedgerService:_commitRegistration(plan: any)
	if plan.existing then return end
	self._entities[plan.key] = plan.state
	for _, event in plan.state.events do self._eventsById[event.eventId] = copy(event) end
end

function ProvenanceLedgerService:registerRecord(record: any, events: any)
	if not ValueValidator.isArray(events) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.provenance.registration_events")
	end
	local plan = self:_prepareRegistration(record, events)
	if not plan.ok then return plan end
	self:_commitRegistration(plan.value)
	return success({
		entityType = plan.value.state.entityType,
		entityId = plan.value.state.entityId,
		eventCount = #plan.value.state.events,
		ownerUserId = plan.value.state.ownerUserId,
	}, plan.value.existing)
end

function ProvenanceLedgerService:registerRecovery(recovery: any)
	local validation = RecoveryResultValidator.validate(recovery)
	if not validation.ok then return validation end
	local records = { recovery.vehicleRecord }
	for _, partRecord in recovery.partRecords do table.insert(records, partRecord) end
	local plans = {}
	local registeredEntityCount = 0
	local eventCount = 0
	for _, record in records do
		local entityType = ProvenanceTypes.entityTypeForId(record.uid)
		if entityType == nil then
			return Result.err(ErrorCodes.INTERNAL_FAILURE, "error.provenance.recovery_entity")
		end
		local events = eventsForRecord(recovery.provenanceEvents, entityType, record.uid)
		local plan = self:_prepareRegistration(record, events)
		if not plan.ok then return plan end
		table.insert(plans, plan.value)
		if not plan.value.existing then registeredEntityCount += 1 end
		eventCount += #events
	end
	for _, plan in plans do self:_commitRegistration(plan) end
	return success({
		registeredEntityCount = registeredEntityCount,
		entityCount = #records,
		eventCount = eventCount,
	}, registeredEntityCount == 0)
end

local function validateAppendInput(input: any, allowPartRemoval: boolean?)
	if not hasOnlyKeys(input, APPEND_KEYS)
		or not Id.isOperationId(input.operationId)
		or not positiveUserId(input.actorUserId)
		or not positiveUserId(input.expectedOwnerUserId) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.provenance.append_input")
	end
	local eventIds = ProvenanceTypes.EventDefinitionIds
	if input.eventDefinitionId == eventIds.Discovered then
		if not Id.isDefinitionId(input.discoveryDefinitionId)
			or input.newOwnerUserId ~= nil
			or input.relatedVehicleId ~= nil
			or input.relatedPartId ~= nil
			or input.slotDefinitionId ~= nil
			or input.destinationDefinitionId ~= nil then
			return Result.err(ErrorCodes.VALIDATION_FAILED, "error.provenance.discovery_input")
		end
	elseif input.eventDefinitionId == eventIds.OwnershipTransferred then
		if not positiveUserId(input.newOwnerUserId)
			or input.discoveryDefinitionId ~= nil
			or input.relatedVehicleId ~= nil
			or input.relatedPartId ~= nil
			or input.slotDefinitionId ~= nil
			or input.destinationDefinitionId ~= nil then
			return Result.err(ErrorCodes.VALIDATION_FAILED, "error.provenance.ownership_input")
		end
	elseif input.eventDefinitionId == eventIds.PartRemoved then
		local exactlyOneRelatedEntity = (input.relatedVehicleId ~= nil) ~= (input.relatedPartId ~= nil)
		if allowPartRemoval ~= true
			or input.newOwnerUserId ~= nil
			or input.discoveryDefinitionId ~= nil
			or not exactlyOneRelatedEntity
			or (input.relatedVehicleId ~= nil and not Id.isUniqueId(input.relatedVehicleId, "veh"))
			or (input.relatedPartId ~= nil and not Id.isUniqueId(input.relatedPartId, "part"))
			or not Id.isDefinitionId(input.slotDefinitionId)
			or input.destinationDefinitionId ~= PartRemovalConfig.DestinationDefinitionId then
			return Result.err(ErrorCodes.VALIDATION_FAILED, "error.provenance.part_removed_input")
		end
	else
		return Result.err(ErrorCodes.INVALID_STATE, "error.provenance.append_event")
	end
	return Result.ok(input)
end

local function projectRecord(record: any, event: any, options: any?)
	local nextRecord = copy(record)
	table.insert(nextRecord.provenance.historyEventIds, event.eventId)
	nextRecord.updatedAt = math.max(nextRecord.updatedAt, event.recordedAt)
	if event.eventDefinitionId == ProvenanceTypes.EventDefinitionIds.Discovered then
		if event.entityType == ProvenanceTypes.EntityTypes.Vehicle then
			if nextRecord.provenance.discoveredAt ~= nil or nextRecord.provenance.originalDiscovererUserId ~= nil then
				return Result.err(ErrorCodes.INVALID_STATE, "error.provenance.already_discovered")
			end
			nextRecord.provenance.discoveredAt = event.occurredAt
			nextRecord.provenance.originalDiscovererUserId = event.actorUserId
		else
			if nextRecord.discovery.discoveredAt ~= nil or nextRecord.discovery.originalDiscovererUserId ~= nil then
				return Result.err(ErrorCodes.INVALID_STATE, "error.provenance.already_discovered")
			end
			nextRecord.discovery.discoveredAt = event.occurredAt
			nextRecord.discovery.originalDiscovererUserId = event.actorUserId
		end
	elseif event.eventDefinitionId == ProvenanceTypes.EventDefinitionIds.OwnershipTransferred then
		if event.entityType == ProvenanceTypes.EntityTypes.Vehicle then
			if not CustodyConfig.TransferableVehicleStates[nextRecord.state] then
				return Result.err(ErrorCodes.INVALID_STATE, "error.provenance.vehicle_transfer_state")
			end
			if next(nextRecord.installedPartIds) ~= nil and not (options and options.allowCustodyBundle) then
				return Result.err(ErrorCodes.INVALID_STATE, "error.provenance.vehicle_transfer_bundle_required")
			end
			nextRecord.ownerUserId = event.ownerUserIdAfter
		else
			local transferable = nextRecord.location.state == PartRecordTypes.LocationStates.Inventory
				or (options and options.allowCustodyBundle and nextRecord.location.state == PartRecordTypes.LocationStates.Installed)
			if not transferable then
				return Result.err(ErrorCodes.INVALID_STATE, "error.provenance.part_transfer_location")
			end
			nextRecord.location.ownerUserId = event.ownerUserIdAfter
		end
		if nextRecord.lockedByOperationId == event.operationId then nextRecord.lockedByOperationId = nil end
		nextRecord.marketData.previousOwnerCount += 1
	elseif event.eventDefinitionId == ProvenanceTypes.EventDefinitionIds.PartRemoved then
		if not (options and options.allowPartRemoval)
			or nextRecord.lockedByOperationId ~= event.operationId then
			return Result.err(ErrorCodes.CONFLICT, "error.provenance.part_removal_lock")
		end
		if event.entityType == ProvenanceTypes.EntityTypes.Vehicle then
			local relatedPartId = event.context.relatedPartId
			local slotDefinitionId = event.context.slotDefinitionId
			if not PartRemovalConfig.AllowedVehicleStates[nextRecord.state] then
				return Result.err(ErrorCodes.INVALID_STATE, "error.provenance.part_removal_vehicle_state")
			end
			if nextRecord.installedPartIds[slotDefinitionId] ~= relatedPartId then
				return Result.err(ErrorCodes.CONFLICT, "error.provenance.part_removal_vehicle_link")
			end
			if #nextRecord.removedPartHistory >= PartRemovalConfig.MaximumRemovedPartHistory then
				return Result.err(ErrorCodes.INVALID_STATE, "error.provenance.part_removal_history_capacity")
			end
			nextRecord.installedPartIds[slotDefinitionId] = nil
			table.insert(nextRecord.removedPartHistory, {
				partId = relatedPartId,
				slotDefinitionId = slotDefinitionId,
				removedAt = event.recordedAt,
				operationId = event.operationId,
			})
		else
			if nextRecord.location.state ~= PartRecordTypes.LocationStates.Installed
				or nextRecord.location.vehicleId ~= event.context.relatedVehicleId
				or nextRecord.location.slotDefinitionId ~= event.context.slotDefinitionId then
				return Result.err(ErrorCodes.CONFLICT, "error.provenance.part_removal_part_link")
			end
			nextRecord.location.state = PartRecordTypes.LocationStates.Inventory
			nextRecord.location.vehicleId = nil
			nextRecord.location.slotDefinitionId = nil
		end
		nextRecord.lockedByOperationId = nil
	end
	local validation = if event.entityType == ProvenanceTypes.EntityTypes.Vehicle
		then VehicleRecordValidator.validate(nextRecord)
		else PartRecordValidator.validate(nextRecord)
	if not validation.ok then return validation end
	return Result.ok(nextRecord)
end

function ProvenanceLedgerService:_prepareAppend(record: any, input: any, options: any?)
	local identity = recordIdentity(record)
	if not identity.ok then return identity end
	local inputValidation = validateAppendInput(input, options and options.allowPartRemoval)
	if not inputValidation.ok then return inputValidation end
	local key = entityKey(identity.value.entityType, identity.value.entityId)
	local operationKey = input.operationId .. ":" .. key .. ":" .. input.eventDefinitionId
	local requestFingerprint = canonical({
		entityType = identity.value.entityType,
		entityId = identity.value.entityId,
		eventDefinitionId = input.eventDefinitionId,
		actorUserId = input.actorUserId,
		expectedOwnerUserId = input.expectedOwnerUserId,
		newOwnerUserId = input.newOwnerUserId,
		discoveryDefinitionId = input.discoveryDefinitionId,
		relatedVehicleId = input.relatedVehicleId,
		relatedPartId = input.relatedPartId,
		slotDefinitionId = input.slotDefinitionId,
		destinationDefinitionId = input.destinationDefinitionId,
	})
	local previousOperation = self._operations[operationKey]
	if previousOperation ~= nil then
		if previousOperation.requestFingerprint ~= requestFingerprint then
			return Result.err(ErrorCodes.CONFLICT, "error.provenance.operation_reused")
		end
		return Result.ok({ replayed = true, outcome = copy(previousOperation.outcome) })
	end

	local state = self._entities[key]
	if state == nil then return Result.err(ErrorCodes.NOT_FOUND, "error.provenance.entity") end
	if not historyIdsMatch(identity.value.historyEventIds, state.historyEventIds)
		or identity.value.ownerUserId ~= state.ownerUserId
		or immutableRecordFingerprint(record, identity.value.entityType) ~= state.immutableRecordFingerprint then
		return Result.err(ErrorCodes.CONFLICT, "error.provenance.stale_record")
	end
	if #state.events >= self._maxEventsPerEntity then
		return Result.err(ErrorCodes.INVALID_STATE, "error.provenance.capacity")
	end
	if input.expectedOwnerUserId ~= state.ownerUserId then
		return Result.err(ErrorCodes.CONFLICT, "error.provenance.expected_owner")
	end
	if input.actorUserId ~= state.ownerUserId then
		return Result.err(ErrorCodes.UNAUTHORIZED, "error.provenance.actor")
	end
	if input.eventDefinitionId == ProvenanceTypes.EventDefinitionIds.OwnershipTransferred
		and input.newOwnerUserId == state.ownerUserId then
		return Result.err(ErrorCodes.INVALID_STATE, "error.provenance.same_owner")
	end
	if (input.eventDefinitionId == ProvenanceTypes.EventDefinitionIds.OwnershipTransferred
		or input.eventDefinitionId == ProvenanceTypes.EventDefinitionIds.PartRemoved)
		and record.lockedByOperationId ~= nil
		and record.lockedByOperationId ~= input.operationId then
		return Result.err(ErrorCodes.CONFLICT, "error.provenance.operation_lock")
	end

	local clockValue = options and options.eventTime or nil
	if clockValue == nil then
		local clockOk, resolvedClockValue = pcall(self._clock)
		if not clockOk or not ValueValidator.isNonNegativeInteger(resolvedClockValue) then
			return Result.err(ErrorCodes.INTERNAL_FAILURE, "error.provenance.clock")
		end
		clockValue = resolvedClockValue
	elseif not ValueValidator.isNonNegativeInteger(clockValue) then
		return Result.err(ErrorCodes.INTERNAL_FAILURE, "error.provenance.clock")
	end
	local previousEvent = state.events[#state.events]
	local eventTime = math.max(previousEvent.recordedAt, clockValue)
	local eventIdOk, eventId = pcall(self._eventIdFactory)
	if not eventIdOk or not Id.isUniqueId(eventId, "history") then
		return Result.err(ErrorCodes.INTERNAL_FAILURE, "error.provenance.event_id")
	end
	if self._eventsById[eventId] ~= nil or (options and options.reservedEventIds and options.reservedEventIds[eventId]) then
		return Result.err(ErrorCodes.CONFLICT, "error.provenance.event_id_collision")
	end
	local ownerUserIdAfter = if input.eventDefinitionId == ProvenanceTypes.EventDefinitionIds.OwnershipTransferred
		then input.newOwnerUserId
		else state.ownerUserId
	local context = {}
	if input.eventDefinitionId == ProvenanceTypes.EventDefinitionIds.Discovered then
		context.discoveryDefinitionId = input.discoveryDefinitionId
	elseif input.eventDefinitionId == ProvenanceTypes.EventDefinitionIds.PartRemoved then
		context.relatedVehicleId = input.relatedVehicleId
		context.relatedPartId = input.relatedPartId
		context.slotDefinitionId = input.slotDefinitionId
		context.destinationDefinitionId = input.destinationDefinitionId
	end
	local event = {
		schemaVersion = ProvenanceTypes.CURRENT_SCHEMA_VERSION,
		eventId = eventId,
		eventDefinitionId = input.eventDefinitionId,
		entityType = state.entityType,
		entityId = state.entityId,
		sequence = #state.events + 1,
		previousEventId = previousEvent.eventId,
		operationId = input.operationId,
		actorUserId = input.actorUserId,
		ownerUserIdBefore = state.ownerUserId,
		ownerUserIdAfter = ownerUserIdAfter,
		occurredAt = eventTime,
		recordedAt = eventTime,
		context = context,
	}
	local eventValidation = ProvenanceEventValidator.validate(event)
	if not eventValidation.ok then return eventValidation end
	local candidateHistory = copy(state.events)
	table.insert(candidateHistory, event)
	local chainValidation = ProvenanceEventValidator.validateChain(candidateHistory, state.entityType, state.entityId)
	if not chainValidation.ok then return chainValidation end
	local projected = projectRecord(record, event, options)
	if not projected.ok then return projected end
	if immutableRecordFingerprint(projected.value, identity.value.entityType) ~= state.immutableRecordFingerprint then
		return Result.err(ErrorCodes.CONFLICT, "error.provenance.immutable_identity")
	end
	return Result.ok({
		replayed = false,
		state = state,
		event = event,
		record = projected.value,
		operationKey = operationKey,
		requestFingerprint = requestFingerprint,
	})
end

function ProvenanceLedgerService:_commitPrepared(plan: any)
	local storedEvent = copy(plan.event)
	table.insert(plan.state.events, storedEvent)
	table.insert(plan.state.historyEventIds, plan.event.eventId)
	plan.state.ownerUserId = plan.event.ownerUserIdAfter
	self._eventsById[plan.event.eventId] = storedEvent
	local outcome = { event = plan.event, record = plan.record }
	self._operations[plan.operationKey] = {
		requestFingerprint = plan.requestFingerprint,
		outcome = copy(outcome),
	}
	return outcome
end

function ProvenanceLedgerService:append(record: any, input: any)
	local prepared = self:_prepareAppend(record, input)
	if not prepared.ok then return prepared end
	if prepared.value.replayed then return success(prepared.value.outcome, true) end
	local plan = prepared.value
	if self._onAppend then
		local sinkOk, accepted = pcall(self._onAppend, DeepFreeze.copy(plan.event), DeepFreeze.copy(plan.record))
		if not sinkOk or accepted == false then
			return Result.err(ErrorCodes.PERSISTENCE_UNAVAILABLE, "error.provenance.event_sink")
		end
	end
	local outcome = self:_commitPrepared(plan)
	return success(outcome)
end

local DISCOVERY_BUNDLE_KEYS = {
	operationId = true,
	actorUserId = true,
	expectedOwnerUserId = true,
	discoveryDefinitionId = true,
	relatedVehicleId = true,
}

function ProvenanceLedgerService:appendDiscoveryBundle(vehicleRecord: any, partRecords: any, input: any)
	if not hasOnlyKeys(input, DISCOVERY_BUNDLE_KEYS)
		or not Id.isOperationId(input.operationId)
		or not positiveUserId(input.actorUserId)
		or not positiveUserId(input.expectedOwnerUserId)
		or not Id.isDefinitionId(input.discoveryDefinitionId)
		or not Id.isUniqueId(input.relatedVehicleId, "veh")
		or not ValueValidator.isArray(partRecords)
		or #partRecords == 0 then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.provenance.discovery_bundle_input")
	end
	local vehicleIdentity = recordIdentity(vehicleRecord)
	if not vehicleIdentity.ok then return vehicleIdentity end
	if vehicleIdentity.value.entityType ~= ProvenanceTypes.EntityTypes.Vehicle
		or vehicleRecord.uid ~= input.relatedVehicleId then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.provenance.discovery_bundle_vehicle")
	end
	if vehicleIdentity.value.ownerUserId ~= input.expectedOwnerUserId then
		return Result.err(ErrorCodes.CONFLICT, "error.provenance.discovery_bundle_owner")
	end
	if input.actorUserId ~= input.expectedOwnerUserId then
		return Result.err(ErrorCodes.UNAUTHORIZED, "error.provenance.discovery_bundle_actor")
	end

	local installedCount = 0
	for _ in vehicleRecord.installedPartIds do installedCount += 1 end
	if installedCount ~= #partRecords then
		return Result.err(ErrorCodes.CONFLICT, "error.provenance.discovery_bundle_completeness")
	end
	local orderedParts = {}
	local seenPartIds = {}
	for _, partRecord in partRecords do
		local partIdentity = recordIdentity(partRecord)
		if not partIdentity.ok then return partIdentity end
		if partIdentity.value.entityType ~= ProvenanceTypes.EntityTypes.Part
			or seenPartIds[partRecord.uid]
			or partRecord.location.state ~= PartRecordTypes.LocationStates.Installed
			or partRecord.location.vehicleId ~= vehicleRecord.uid
			or vehicleRecord.installedPartIds[partRecord.location.slotDefinitionId] ~= partRecord.uid
			or partIdentity.value.ownerUserId ~= vehicleIdentity.value.ownerUserId then
			return Result.err(ErrorCodes.CONFLICT, "error.provenance.discovery_bundle_part")
		end
		seenPartIds[partRecord.uid] = true
		table.insert(orderedParts, partRecord)
	end
	for _, partId in vehicleRecord.installedPartIds do
		if not seenPartIds[partId] then
			return Result.err(ErrorCodes.CONFLICT, "error.provenance.discovery_bundle_missing_part")
		end
	end
	table.sort(orderedParts, function(first, second) return first.uid < second.uid end)

	if self._onAppend ~= nil and self._onAppendBatch == nil then
		return Result.err(ErrorCodes.PERSISTENCE_UNAVAILABLE, "error.provenance.batch_sink_required")
	end
	local clockOk, clockValue = pcall(self._clock)
	if not clockOk or not ValueValidator.isNonNegativeInteger(clockValue) then
		return Result.err(ErrorCodes.INTERNAL_FAILURE, "error.provenance.clock")
	end
	local commonEventTime = clockValue
	for _, partRecord in orderedParts do
		local state = self._entities[entityKey(ProvenanceTypes.EntityTypes.Part, partRecord.uid)]
		if state == nil then return Result.err(ErrorCodes.NOT_FOUND, "error.provenance.entity") end
		commonEventTime = math.max(commonEventTime, state.events[#state.events].recordedAt)
	end

	local plans = {}
	local reservedEventIds = {}
	local replayedCount = 0
	for _, partRecord in orderedParts do
		local prepared = self:_prepareAppend(partRecord, {
			operationId = input.operationId,
			eventDefinitionId = ProvenanceTypes.EventDefinitionIds.Discovered,
			actorUserId = input.actorUserId,
			expectedOwnerUserId = input.expectedOwnerUserId,
			discoveryDefinitionId = input.discoveryDefinitionId,
		}, {
			eventTime = commonEventTime,
			reservedEventIds = reservedEventIds,
		})
		if not prepared.ok then return prepared end
		if prepared.value.replayed then
			replayedCount += 1
		else
			reservedEventIds[prepared.value.event.eventId] = true
		end
		table.insert(plans, prepared.value)
	end
	if replayedCount ~= 0 and replayedCount ~= #plans then
		return Result.err(ErrorCodes.CONFLICT, "error.provenance.discovery_bundle_partial_replay")
	end

	local outcomes = {}
	if replayedCount == #plans then
		for _, plan in plans do table.insert(outcomes, plan.outcome) end
	else
		for _, plan in plans do table.insert(outcomes, { event = plan.event, record = plan.record }) end
	end
	local projectedParts = {}
	local events = {}
	for _, outcome in outcomes do
		table.insert(projectedParts, outcome.record)
		table.insert(events, outcome.event)
	end
	local writeSet = {
		schemaVersion = DiscoveryWriteSetTypes.CURRENT_SCHEMA_VERSION,
		operationId = input.operationId,
		actorUserId = input.actorUserId,
		ownerUserId = input.expectedOwnerUserId,
		discoveryDefinitionId = input.discoveryDefinitionId,
		relatedVehicleId = input.relatedVehicleId,
		partRecords = projectedParts,
		events = events,
		preparedAt = outcomes[1].event.recordedAt,
	}
	local writeSetValidation = DiscoveryWriteSetValidator.validate(writeSet)
	if not writeSetValidation.ok then return writeSetValidation end
	if replayedCount == 0 then
		if self._onAppendBatch then
			local sinkOk, accepted = pcall(self._onAppendBatch, DeepFreeze.copy(writeSet))
			if not sinkOk or accepted == false then
				return Result.err(ErrorCodes.PERSISTENCE_UNAVAILABLE, "error.provenance.batch_sink")
			end
		end
		for _, plan in plans do self:_commitPrepared(plan) end
	end
	return success(writeSet, replayedCount == #plans)
end

local BUNDLE_KEYS = {
	operationId = true,
	actorUserId = true,
	expectedOwnerUserId = true,
	newOwnerUserId = true,
}

function ProvenanceLedgerService:appendOwnershipBundle(vehicleRecord: any, partRecords: any, input: any)
	if not hasOnlyKeys(input, BUNDLE_KEYS)
		or not Id.isOperationId(input.operationId)
		or not positiveUserId(input.actorUserId)
		or not positiveUserId(input.expectedOwnerUserId)
		or not positiveUserId(input.newOwnerUserId)
		or input.newOwnerUserId == input.expectedOwnerUserId
		or not ValueValidator.isArray(partRecords) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.provenance.bundle_input")
	end
	local vehicleIdentity = recordIdentity(vehicleRecord)
	if not vehicleIdentity.ok then return vehicleIdentity end
	if vehicleIdentity.value.entityType ~= ProvenanceTypes.EntityTypes.Vehicle then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.provenance.bundle_vehicle")
	end
	local installedCount = 0
	for _ in vehicleRecord.installedPartIds do installedCount += 1 end
	if installedCount ~= #partRecords then
		return Result.err(ErrorCodes.CONFLICT, "error.provenance.bundle_completeness")
	end

	local orderedParts = {}
	local seenPartIds = {}
	for _, partRecord in partRecords do
		local partIdentity = recordIdentity(partRecord)
		if not partIdentity.ok then return partIdentity end
		if partIdentity.value.entityType ~= ProvenanceTypes.EntityTypes.Part
			or seenPartIds[partRecord.uid]
			or partRecord.location.state ~= PartRecordTypes.LocationStates.Installed
			or partRecord.location.vehicleId ~= vehicleRecord.uid
			or vehicleRecord.installedPartIds[partRecord.location.slotDefinitionId] ~= partRecord.uid
			or partIdentity.value.ownerUserId ~= vehicleIdentity.value.ownerUserId then
			return Result.err(ErrorCodes.CONFLICT, "error.provenance.bundle_part")
		end
		seenPartIds[partRecord.uid] = true
		table.insert(orderedParts, partRecord)
	end
	table.sort(orderedParts, function(first, second) return first.uid < second.uid end)
	for _, partId in vehicleRecord.installedPartIds do
		if not seenPartIds[partId] then
			return Result.err(ErrorCodes.CONFLICT, "error.provenance.bundle_missing_part")
		end
	end

	if self._onAppend ~= nil and self._onAppendBatch == nil then
		return Result.err(ErrorCodes.PERSISTENCE_UNAVAILABLE, "error.provenance.batch_sink_required")
	end
	local clockOk, clockValue = pcall(self._clock)
	if not clockOk or not ValueValidator.isNonNegativeInteger(clockValue) then
		return Result.err(ErrorCodes.INTERNAL_FAILURE, "error.provenance.clock")
	end
	local records = { vehicleRecord }
	for _, partRecord in orderedParts do table.insert(records, partRecord) end
	local plans = {}
	local reservedEventIds = {}
	local replayedCount = 0
	for _, record in records do
		local prepared = self:_prepareAppend(record, {
			operationId = input.operationId,
			eventDefinitionId = ProvenanceTypes.EventDefinitionIds.OwnershipTransferred,
			actorUserId = input.actorUserId,
			expectedOwnerUserId = input.expectedOwnerUserId,
			newOwnerUserId = input.newOwnerUserId,
		}, {
			allowCustodyBundle = true,
			eventTime = clockValue,
			reservedEventIds = reservedEventIds,
		})
		if not prepared.ok then return prepared end
		if prepared.value.replayed then
			replayedCount += 1
		else
			reservedEventIds[prepared.value.event.eventId] = true
		end
		table.insert(plans, prepared.value)
	end
	if replayedCount ~= 0 and replayedCount ~= #plans then
		return Result.err(ErrorCodes.CONFLICT, "error.provenance.bundle_partial_replay")
	end

	local outcomes = {}
	if replayedCount == #plans then
		for _, plan in plans do table.insert(outcomes, plan.outcome) end
	else
		for _, plan in plans do table.insert(outcomes, { event = plan.event, record = plan.record }) end
	end

	local projectedParts = {}
	local events = {}
	local preparedAt = 0
	for index, outcome in outcomes do
		table.insert(events, outcome.event)
		preparedAt = math.max(preparedAt, outcome.event.recordedAt)
		if index > 1 then table.insert(projectedParts, outcome.record) end
	end
	local writeSet = {
		schemaVersion = CustodyWriteSetTypes.CURRENT_SCHEMA_VERSION,
		operationId = input.operationId,
		actorUserId = input.actorUserId,
		ownerUserIdBefore = input.expectedOwnerUserId,
		ownerUserIdAfter = input.newOwnerUserId,
		vehicleId = outcomes[1].record.uid,
		vehicleRecord = outcomes[1].record,
		partRecords = projectedParts,
		events = events,
		preparedAt = preparedAt,
	}
	local writeSetValidation = CustodyWriteSetValidator.validate(writeSet)
	if not writeSetValidation.ok then return writeSetValidation end
	if replayedCount == 0 then
		if self._onAppendBatch then
			local sinkOk, accepted = pcall(self._onAppendBatch, DeepFreeze.copy(writeSet))
			if not sinkOk or accepted == false then
				return Result.err(ErrorCodes.PERSISTENCE_UNAVAILABLE, "error.provenance.batch_sink")
			end
		end
		for _, plan in plans do self:_commitPrepared(plan) end
	end
	return success(writeSet, replayedCount == #plans)
end

local PART_REMOVAL_KEYS = {
	operationId = true,
	actorUserId = true,
	expectedOwnerUserId = true,
	vehicleId = true,
	partId = true,
	slotDefinitionId = true,
	destinationDefinitionId = true,
}

function ProvenanceLedgerService:appendPartRemoval(vehicleRecord: any, partRecord: any, input: any)
	if not hasOnlyKeys(input, PART_REMOVAL_KEYS)
		or not Id.isOperationId(input.operationId)
		or not positiveUserId(input.actorUserId)
		or not positiveUserId(input.expectedOwnerUserId)
		or not Id.isUniqueId(input.vehicleId, "veh")
		or not Id.isUniqueId(input.partId, "part")
		or not Id.isDefinitionId(input.slotDefinitionId)
		or input.destinationDefinitionId ~= PartRemovalConfig.DestinationDefinitionId then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.provenance.part_removal_input")
	end

	local vehicleIdentity = recordIdentity(vehicleRecord)
	if not vehicleIdentity.ok then return vehicleIdentity end
	local partIdentity = recordIdentity(partRecord)
	if not partIdentity.ok then return partIdentity end
	if vehicleIdentity.value.entityType ~= ProvenanceTypes.EntityTypes.Vehicle
		or partIdentity.value.entityType ~= ProvenanceTypes.EntityTypes.Part
		or vehicleRecord.uid ~= input.vehicleId
		or partRecord.uid ~= input.partId then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.provenance.part_removal_identity")
	end
	if vehicleIdentity.value.ownerUserId ~= input.expectedOwnerUserId
		or partIdentity.value.ownerUserId ~= input.expectedOwnerUserId then
		return Result.err(ErrorCodes.CONFLICT, "error.provenance.part_removal_owner")
	end
	if input.actorUserId ~= input.expectedOwnerUserId then
		return Result.err(ErrorCodes.UNAUTHORIZED, "error.provenance.part_removal_actor")
	end
	if not PartRemovalConfig.AllowedVehicleStates[vehicleRecord.state] then
		return Result.err(ErrorCodes.INVALID_STATE, "error.provenance.part_removal_vehicle_state")
	end
	if vehicleRecord.lockedByOperationId ~= input.operationId
		or partRecord.lockedByOperationId ~= input.operationId then
		return Result.err(ErrorCodes.CONFLICT, "error.provenance.part_removal_lock")
	end
	if vehicleRecord.installedPartIds[input.slotDefinitionId] ~= input.partId
		or partRecord.location.state ~= PartRecordTypes.LocationStates.Installed
		or partRecord.location.vehicleId ~= input.vehicleId
		or partRecord.location.slotDefinitionId ~= input.slotDefinitionId then
		return Result.err(ErrorCodes.CONFLICT, "error.provenance.part_removal_link")
	end
	if partRecord.discovery.discoveredAt == nil
		or partRecord.discovery.originalDiscovererUserId == nil then
		return Result.err(ErrorCodes.INVALID_STATE, "error.provenance.part_removal_undiscovered")
	end
	if #vehicleRecord.removedPartHistory >= PartRemovalConfig.MaximumRemovedPartHistory then
		return Result.err(ErrorCodes.INVALID_STATE, "error.provenance.part_removal_history_capacity")
	end
	if self._onAppend ~= nil and self._onAppendBatch == nil then
		return Result.err(ErrorCodes.PERSISTENCE_UNAVAILABLE, "error.provenance.batch_sink_required")
	end

	local vehicleState = self._entities[entityKey(ProvenanceTypes.EntityTypes.Vehicle, input.vehicleId)]
	local partState = self._entities[entityKey(ProvenanceTypes.EntityTypes.Part, input.partId)]
	if vehicleState == nil or partState == nil then
		return Result.err(ErrorCodes.NOT_FOUND, "error.provenance.entity")
	end
	local clockOk, clockValue = pcall(self._clock)
	if not clockOk or not ValueValidator.isNonNegativeInteger(clockValue) then
		return Result.err(ErrorCodes.INTERNAL_FAILURE, "error.provenance.clock")
	end
	local commonEventTime = math.max(
		clockValue,
		vehicleState.events[#vehicleState.events].recordedAt,
		partState.events[#partState.events].recordedAt
	)

	local plans = {}
	local reservedEventIds = {}
	local replayedCount = 0
	local appendRequests = {
		{
			record = vehicleRecord,
			input = {
				operationId = input.operationId,
				eventDefinitionId = ProvenanceTypes.EventDefinitionIds.PartRemoved,
				actorUserId = input.actorUserId,
				expectedOwnerUserId = input.expectedOwnerUserId,
				relatedPartId = input.partId,
				slotDefinitionId = input.slotDefinitionId,
				destinationDefinitionId = input.destinationDefinitionId,
			},
		},
		{
			record = partRecord,
			input = {
				operationId = input.operationId,
				eventDefinitionId = ProvenanceTypes.EventDefinitionIds.PartRemoved,
				actorUserId = input.actorUserId,
				expectedOwnerUserId = input.expectedOwnerUserId,
				relatedVehicleId = input.vehicleId,
				slotDefinitionId = input.slotDefinitionId,
				destinationDefinitionId = input.destinationDefinitionId,
			},
		},
	}
	for _, request in appendRequests do
		local prepared = self:_prepareAppend(request.record, request.input, {
			allowPartRemoval = true,
			eventTime = commonEventTime,
			reservedEventIds = reservedEventIds,
		})
		if not prepared.ok then return prepared end
		if prepared.value.replayed then
			replayedCount += 1
		else
			reservedEventIds[prepared.value.event.eventId] = true
		end
		table.insert(plans, prepared.value)
	end
	if replayedCount ~= 0 and replayedCount ~= #plans then
		return Result.err(ErrorCodes.CONFLICT, "error.provenance.part_removal_partial_replay")
	end

	local outcomes = {}
	if replayedCount == #plans then
		for _, plan in plans do table.insert(outcomes, plan.outcome) end
	else
		for _, plan in plans do table.insert(outcomes, { event = plan.event, record = plan.record }) end
	end
	local writeSet = {
		schemaVersion = PartRemovalTypes.WRITE_SET_SCHEMA_VERSION,
		operationId = input.operationId,
		actorUserId = input.actorUserId,
		vehicleId = input.vehicleId,
		partId = input.partId,
		slotDefinitionId = input.slotDefinitionId,
		destinationDefinitionId = input.destinationDefinitionId,
		vehicleRecord = outcomes[1].record,
		partRecord = outcomes[2].record,
		events = { outcomes[1].event, outcomes[2].event },
		preparedAt = outcomes[1].event.recordedAt,
	}
	local writeSetValidation = PartRemovalWriteSetValidator.validate(writeSet)
	if not writeSetValidation.ok then return writeSetValidation end
	if replayedCount == 0 then
		if self._onAppendBatch then
			local sinkOk, accepted = pcall(self._onAppendBatch, DeepFreeze.copy(writeSet))
			if not sinkOk or accepted == false then
				return Result.err(ErrorCodes.PERSISTENCE_UNAVAILABLE, "error.provenance.batch_sink")
			end
		end
		for _, plan in plans do self:_commitPrepared(plan) end
	end
	return success(writeSet, replayedCount == #plans)
end

function ProvenanceLedgerService:getHistory(entityType: string, entityId: string)
	if not validEntityIdentity(entityType, entityId) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.provenance.entity_identity")
	end
	local state = self._entities[entityKey(entityType, entityId)]
	if state == nil then return Result.err(ErrorCodes.NOT_FOUND, "error.provenance.entity") end
	local chain = ProvenanceEventValidator.validateChain(state.events, entityType, entityId)
	if not chain.ok then return chain end
	return success(state.events)
end

function ProvenanceLedgerService:getEvent(eventId: string)
	if not Id.isUniqueId(eventId, "history") then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.provenance.event_identity")
	end
	local event = self._eventsById[eventId]
	if event == nil then return Result.err(ErrorCodes.NOT_FOUND, "error.provenance.event_missing") end
	return success(event)
end

function ProvenanceLedgerService:getCurrentOwner(entityType: string, entityId: string)
	if not validEntityIdentity(entityType, entityId) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.provenance.entity_identity")
	end
	local state = self._entities[entityKey(entityType, entityId)]
	if state == nil then return Result.err(ErrorCodes.NOT_FOUND, "error.provenance.entity") end
	return Result.ok(state.ownerUserId)
end

return ProvenanceLedgerService
