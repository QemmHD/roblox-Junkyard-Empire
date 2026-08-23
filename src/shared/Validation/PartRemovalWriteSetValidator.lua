--!strict

local PartRemovalConfig = require(script.Parent.Parent.Config.PartRemovalConfig)
local PartRecordTypes = require(script.Parent.Parent.Types.PartRecordTypes)
local PartRemovalTypes = require(script.Parent.Parent.Types.PartRemovalTypes)
local ProvenanceTypes = require(script.Parent.Parent.Types.ProvenanceTypes)
local ErrorCodes = require(script.Parent.Parent.Util.ErrorCodes)
local Id = require(script.Parent.Parent.Util.Id)
local Result = require(script.Parent.Parent.Util.Result)
local ValueValidator = require(script.Parent.ValueValidator)
local PartRecordValidator = require(script.Parent.PartRecordValidator)
local ProvenanceEventValidator = require(script.Parent.ProvenanceEventValidator)
local VehicleRecordValidator = require(script.Parent.VehicleRecordValidator)

local PartRemovalWriteSetValidator = {}

local WRITE_SET_KEYS = {
	schemaVersion = true,
	operationId = true,
	actorUserId = true,
	vehicleId = true,
	partId = true,
	slotDefinitionId = true,
	destinationDefinitionId = true,
	vehicleRecord = true,
	partRecord = true,
	events = true,
	preparedAt = true,
}

local function positiveUserId(value: any): boolean
	return ValueValidator.isNonNegativeInteger(value) and value > 0
end

local function exactFields(value: any): boolean
	if type(value) ~= "table" then return false end
	local count = 0
	for key in value do
		if type(key) ~= "string" or not WRITE_SET_KEYS[key] then return false end
		count += 1
	end
	return count == 11
end

local function recordReferencesEvent(record: any, event: any): boolean
	local historyEventIds = record.provenance.historyEventIds
	return #historyEventIds == event.sequence
		and historyEventIds[#historyEventIds] == event.eventId
		and (#historyEventIds == 1 or historyEventIds[#historyEventIds - 1] == event.previousEventId)
		and record.updatedAt >= event.recordedAt
		and record.lockedByOperationId == nil
end

function PartRemovalWriteSetValidator.validate(writeSet: any)
	if not exactFields(writeSet)
		or writeSet.schemaVersion ~= PartRemovalTypes.WRITE_SET_SCHEMA_VERSION
		or not Id.isOperationId(writeSet.operationId)
		or not positiveUserId(writeSet.actorUserId)
		or not Id.isUniqueId(writeSet.vehicleId, "veh")
		or not Id.isUniqueId(writeSet.partId, "part")
		or not Id.isDefinitionId(writeSet.slotDefinitionId)
		or writeSet.destinationDefinitionId ~= PartRemovalConfig.DestinationDefinitionId
		or not ValueValidator.isArray(writeSet.events)
		or #writeSet.events ~= 2
		or not ValueValidator.isNonNegativeInteger(writeSet.preparedAt) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.part_removal_write_set.identity")
	end

	local vehicleValidation = VehicleRecordValidator.validate(writeSet.vehicleRecord)
	if not vehicleValidation.ok then return vehicleValidation end
	local partValidation = PartRecordValidator.validate(writeSet.partRecord)
	if not partValidation.ok then return partValidation end
	local vehicle = writeSet.vehicleRecord
	local part = writeSet.partRecord
	if vehicle.uid ~= writeSet.vehicleId
		or vehicle.ownerUserId ~= writeSet.actorUserId
		or not PartRemovalConfig.AllowedVehicleStates[vehicle.state]
		or vehicle.installedPartIds[writeSet.slotDefinitionId] ~= nil
		or part.uid ~= writeSet.partId
		or part.location.ownerUserId ~= writeSet.actorUserId
		or part.location.state ~= PartRecordTypes.LocationStates.Inventory
		or part.location.vehicleId ~= nil
		or part.location.slotDefinitionId ~= nil
		or part.discovery.discoveredAt == nil
		or part.discovery.originalDiscovererUserId == nil then
		return Result.err(ErrorCodes.INVALID_STATE, "error.part_removal_write_set.records")
	end

	local removalHistory = vehicle.removedPartHistory
	local removalEntry = removalHistory[#removalHistory]
	if removalEntry == nil
		or removalEntry.partId ~= writeSet.partId
		or removalEntry.slotDefinitionId ~= writeSet.slotDefinitionId
		or removalEntry.operationId ~= writeSet.operationId
		or removalEntry.removedAt ~= writeSet.preparedAt then
		return Result.err(ErrorCodes.CONFLICT, "error.part_removal_write_set.removal_history")
	end

	local eventsByEntityId = {}
	for _, event in writeSet.events do
		local eventValidation = ProvenanceEventValidator.validate(event)
		if not eventValidation.ok then return eventValidation end
		if event.eventDefinitionId ~= ProvenanceTypes.EventDefinitionIds.PartRemoved
			or event.operationId ~= writeSet.operationId
			or event.actorUserId ~= writeSet.actorUserId
			or event.ownerUserIdBefore ~= writeSet.actorUserId
			or event.ownerUserIdAfter ~= writeSet.actorUserId
			or event.recordedAt ~= writeSet.preparedAt
			or eventsByEntityId[event.entityId] ~= nil then
			return Result.err(ErrorCodes.CONFLICT, "error.part_removal_write_set.event")
		end
		eventsByEntityId[event.entityId] = event
	end

	local vehicleEvent = eventsByEntityId[writeSet.vehicleId]
	local partEvent = eventsByEntityId[writeSet.partId]
	if vehicleEvent == nil or vehicleEvent.entityType ~= ProvenanceTypes.EntityTypes.Vehicle
		or vehicleEvent.context.relatedPartId ~= writeSet.partId
		or vehicleEvent.context.relatedVehicleId ~= nil
		or vehicleEvent.context.slotDefinitionId ~= writeSet.slotDefinitionId
		or vehicleEvent.context.destinationDefinitionId ~= writeSet.destinationDefinitionId
		or not recordReferencesEvent(vehicle, vehicleEvent) then
		return Result.err(ErrorCodes.CONFLICT, "error.part_removal_write_set.vehicle_event")
	end
	if partEvent == nil or partEvent.entityType ~= ProvenanceTypes.EntityTypes.Part
		or partEvent.context.relatedVehicleId ~= writeSet.vehicleId
		or partEvent.context.relatedPartId ~= nil
		or partEvent.context.slotDefinitionId ~= writeSet.slotDefinitionId
		or partEvent.context.destinationDefinitionId ~= writeSet.destinationDefinitionId
		or not recordReferencesEvent(part, partEvent) then
		return Result.err(ErrorCodes.CONFLICT, "error.part_removal_write_set.part_event")
	end
	return Result.ok({
		vehicleId = writeSet.vehicleId,
		partId = writeSet.partId,
		destinationDefinitionId = writeSet.destinationDefinitionId,
	})
end

return table.freeze(PartRemovalWriteSetValidator)
