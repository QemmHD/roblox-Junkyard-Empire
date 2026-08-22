--!strict

local CustodyConfig = require(script.Parent.Parent.Config.CustodyConfig)
local CustodyWriteSetTypes = require(script.Parent.Parent.Types.CustodyWriteSetTypes)
local ProvenanceTypes = require(script.Parent.Parent.Types.ProvenanceTypes)
local ErrorCodes = require(script.Parent.Parent.Util.ErrorCodes)
local Id = require(script.Parent.Parent.Util.Id)
local Result = require(script.Parent.Parent.Util.Result)
local ValueValidator = require(script.Parent.ValueValidator)
local PartRecordValidator = require(script.Parent.PartRecordValidator)
local ProvenanceEventValidator = require(script.Parent.ProvenanceEventValidator)
local VehicleRecordValidator = require(script.Parent.VehicleRecordValidator)

local CustodyWriteSetValidator = {}

local WRITE_SET_KEYS = {
	schemaVersion = true,
	operationId = true,
	actorUserId = true,
	ownerUserIdBefore = true,
	ownerUserIdAfter = true,
	vehicleId = true,
	vehicleRecord = true,
	partRecords = true,
	events = true,
	preparedAt = true,
}

local function positiveUserId(value: any): boolean
	return ValueValidator.isNonNegativeInteger(value) and value > 0
end

local function hasOnlyWriteSetKeys(value: any): boolean
	if type(value) ~= "table" then return false end
	for key in value do
		if type(key) ~= "string" or not WRITE_SET_KEYS[key] then return false end
	end
	return true
end

local function recordReferencesEvent(record: any, event: any): boolean
	local historyEventIds = record.provenance.historyEventIds
	return #historyEventIds == event.sequence
		and historyEventIds[#historyEventIds] == event.eventId
		and (#historyEventIds == 1 or historyEventIds[#historyEventIds - 1] == event.previousEventId)
		and record.updatedAt >= event.recordedAt
		and record.lockedByOperationId == nil
end

function CustodyWriteSetValidator.validate(writeSet: any)
	if not hasOnlyWriteSetKeys(writeSet)
		or writeSet.schemaVersion ~= CustodyWriteSetTypes.CURRENT_SCHEMA_VERSION
		or not Id.isOperationId(writeSet.operationId)
		or not positiveUserId(writeSet.actorUserId)
		or not positiveUserId(writeSet.ownerUserIdBefore)
		or not positiveUserId(writeSet.ownerUserIdAfter)
		or writeSet.actorUserId ~= writeSet.ownerUserIdBefore
		or writeSet.ownerUserIdBefore == writeSet.ownerUserIdAfter
		or not Id.isUniqueId(writeSet.vehicleId, "veh")
		or not ValueValidator.isNonNegativeInteger(writeSet.preparedAt)
		or not ValueValidator.isArray(writeSet.partRecords)
		or not ValueValidator.isArray(writeSet.events)
		or #writeSet.events ~= #writeSet.partRecords + 1 then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.custody_write_set.identity")
	end

	local vehicleValidation = VehicleRecordValidator.validate(writeSet.vehicleRecord)
	if not vehicleValidation.ok then return vehicleValidation end
	local vehicle = writeSet.vehicleRecord
	if vehicle.uid ~= writeSet.vehicleId
		or vehicle.ownerUserId ~= writeSet.ownerUserIdAfter
		or not CustodyConfig.TransferableVehicleStates[vehicle.state]
		or vehicle.marketData.previousOwnerCount < 1 then
		return Result.err(ErrorCodes.INVALID_STATE, "error.custody_write_set.vehicle")
	end

	local eventsByEntityId = {}
	local seenEventIds = {}
	local maximumRecordedAt = 0
	for _, event in writeSet.events do
		local eventValidation = ProvenanceEventValidator.validate(event)
		if not eventValidation.ok then return eventValidation end
		if event.eventDefinitionId ~= ProvenanceTypes.EventDefinitionIds.OwnershipTransferred
			or event.operationId ~= writeSet.operationId
			or event.actorUserId ~= writeSet.actorUserId
			or event.ownerUserIdBefore ~= writeSet.ownerUserIdBefore
			or event.ownerUserIdAfter ~= writeSet.ownerUserIdAfter
			or event.recordedAt > writeSet.preparedAt
			or seenEventIds[event.eventId]
			or eventsByEntityId[event.entityId] ~= nil then
			return Result.err(ErrorCodes.CONFLICT, "error.custody_write_set.event")
		end
		eventsByEntityId[event.entityId] = event
		seenEventIds[event.eventId] = true
		maximumRecordedAt = math.max(maximumRecordedAt, event.recordedAt)
	end
	if maximumRecordedAt ~= writeSet.preparedAt then
		return Result.err(ErrorCodes.CONFLICT, "error.custody_write_set.timestamp")
	end

	local vehicleEvent = eventsByEntityId[vehicle.uid]
	if vehicleEvent == nil or vehicleEvent.entityType ~= ProvenanceTypes.EntityTypes.Vehicle
		or not recordReferencesEvent(vehicle, vehicleEvent) then
		return Result.err(ErrorCodes.CONFLICT, "error.custody_write_set.vehicle_event")
	end

	local installedCount = 0
	for _ in vehicle.installedPartIds do installedCount += 1 end
	if installedCount ~= #writeSet.partRecords then
		return Result.err(ErrorCodes.CONFLICT, "error.custody_write_set.part_count")
	end
	local seenPartIds = {}
	for _, part in writeSet.partRecords do
		local partValidation = PartRecordValidator.validate(part)
		if not partValidation.ok then return partValidation end
		local event = eventsByEntityId[part.uid]
		if seenPartIds[part.uid]
			or event == nil or event.entityType ~= ProvenanceTypes.EntityTypes.Part
			or part.location.state ~= "Installed"
			or part.location.ownerUserId ~= writeSet.ownerUserIdAfter
			or part.location.vehicleId ~= vehicle.uid
			or vehicle.installedPartIds[part.location.slotDefinitionId] ~= part.uid
			or part.marketData.previousOwnerCount < 1
			or not recordReferencesEvent(part, event) then
			return Result.err(ErrorCodes.CONFLICT, "error.custody_write_set.part")
		end
		seenPartIds[part.uid] = true
	end
	for _, partId in vehicle.installedPartIds do
		if not seenPartIds[partId] then
			return Result.err(ErrorCodes.CONFLICT, "error.custody_write_set.missing_part")
		end
	end
	return Result.ok({
		entityCount = #writeSet.events,
		partCount = #writeSet.partRecords,
		ownerUserIdAfter = writeSet.ownerUserIdAfter,
	})
end

return table.freeze(CustodyWriteSetValidator)
