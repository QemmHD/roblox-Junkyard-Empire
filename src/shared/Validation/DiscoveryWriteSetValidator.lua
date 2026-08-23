--!strict

local DiscoveryWriteSetTypes = require(script.Parent.Parent.Types.DiscoveryWriteSetTypes)
local PartRecordTypes = require(script.Parent.Parent.Types.PartRecordTypes)
local ProvenanceTypes = require(script.Parent.Parent.Types.ProvenanceTypes)
local ErrorCodes = require(script.Parent.Parent.Util.ErrorCodes)
local Id = require(script.Parent.Parent.Util.Id)
local Result = require(script.Parent.Parent.Util.Result)
local ValueValidator = require(script.Parent.ValueValidator)
local PartRecordValidator = require(script.Parent.PartRecordValidator)
local ProvenanceEventValidator = require(script.Parent.ProvenanceEventValidator)

local DiscoveryWriteSetValidator = {}

local WRITE_SET_KEYS = {
	schemaVersion = true,
	operationId = true,
	actorUserId = true,
	ownerUserId = true,
	discoveryDefinitionId = true,
	relatedVehicleId = true,
	partRecords = true,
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
	return count == 9
end

local function recordReferencesEvent(record: any, event: any): boolean
	local historyEventIds = record.provenance.historyEventIds
	return #historyEventIds == event.sequence
		and historyEventIds[#historyEventIds] == event.eventId
		and (#historyEventIds == 1 or historyEventIds[#historyEventIds - 1] == event.previousEventId)
		and record.updatedAt >= event.recordedAt
end

function DiscoveryWriteSetValidator.validate(writeSet: any)
	if not exactFields(writeSet)
		or writeSet.schemaVersion ~= DiscoveryWriteSetTypes.CURRENT_SCHEMA_VERSION
		or not Id.isOperationId(writeSet.operationId)
		or not positiveUserId(writeSet.actorUserId)
		or not positiveUserId(writeSet.ownerUserId)
		or writeSet.actorUserId ~= writeSet.ownerUserId
		or not Id.isDefinitionId(writeSet.discoveryDefinitionId)
		or not Id.isUniqueId(writeSet.relatedVehicleId, "veh")
		or not ValueValidator.isArray(writeSet.partRecords)
		or #writeSet.partRecords == 0
		or not ValueValidator.isArray(writeSet.events)
		or #writeSet.events ~= #writeSet.partRecords
		or not ValueValidator.isNonNegativeInteger(writeSet.preparedAt) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.discovery_write_set.identity")
	end

	local recordsById = {}
	for _, partRecord in writeSet.partRecords do
		local recordValidation = PartRecordValidator.validate(partRecord)
		if not recordValidation.ok then return recordValidation end
		if recordsById[partRecord.uid] ~= nil
			or partRecord.location.state ~= PartRecordTypes.LocationStates.Installed
			or partRecord.location.vehicleId ~= writeSet.relatedVehicleId
			or partRecord.location.ownerUserId ~= writeSet.ownerUserId
			or partRecord.discovery.discoveredAt == nil
			or partRecord.discovery.originalDiscovererUserId ~= writeSet.actorUserId then
			return Result.err(ErrorCodes.CONFLICT, "error.discovery_write_set.part_record")
		end
		recordsById[partRecord.uid] = partRecord
	end

	local eventIds = {}
	local seenPartIds = {}
	for _, event in writeSet.events do
		local eventValidation = ProvenanceEventValidator.validate(event)
		if not eventValidation.ok then return eventValidation end
		local partRecord = recordsById[event.entityId]
		if eventIds[event.eventId] or seenPartIds[event.entityId] or partRecord == nil
			or event.eventDefinitionId ~= ProvenanceTypes.EventDefinitionIds.Discovered
			or event.entityType ~= ProvenanceTypes.EntityTypes.Part
			or event.operationId ~= writeSet.operationId
			or event.actorUserId ~= writeSet.actorUserId
			or event.ownerUserIdBefore ~= writeSet.ownerUserId
			or event.ownerUserIdAfter ~= writeSet.ownerUserId
			or event.context.discoveryDefinitionId ~= writeSet.discoveryDefinitionId
			or event.recordedAt ~= writeSet.preparedAt
			or not recordReferencesEvent(partRecord, event) then
			return Result.err(ErrorCodes.CONFLICT, "error.discovery_write_set.event")
		end
		eventIds[event.eventId] = true
		seenPartIds[event.entityId] = true
	end
	return Result.ok({
		partCount = #writeSet.partRecords,
		relatedVehicleId = writeSet.relatedVehicleId,
	})
end

return table.freeze(DiscoveryWriteSetValidator)
