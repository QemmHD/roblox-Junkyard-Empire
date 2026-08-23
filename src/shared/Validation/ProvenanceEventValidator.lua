--!strict

local ProvenanceConfig = require(script.Parent.Parent.Config.ProvenanceConfig)
local ProvenanceTypes = require(script.Parent.Parent.Types.ProvenanceTypes)
local ErrorCodes = require(script.Parent.Parent.Util.ErrorCodes)
local Id = require(script.Parent.Parent.Util.Id)
local Result = require(script.Parent.Parent.Util.Result)
local ValueValidator = require(script.Parent.ValueValidator)

local ProvenanceEventValidator = {}

local EVENT_KEYS = {
	schemaVersion = true,
	eventId = true,
	eventDefinitionId = true,
	entityType = true,
	entityId = true,
	sequence = true,
	previousEventId = true,
	operationId = true,
	actorUserId = true,
	ownerUserIdBefore = true,
	ownerUserIdAfter = true,
	occurredAt = true,
	recordedAt = true,
	context = true,
}

local CONTEXT_KEYS = {
	sourceDefinitionId = true,
	sourceRegionDefinitionId = true,
	relatedVehicleId = true,
	relatedPartId = true,
	slotDefinitionId = true,
	destinationDefinitionId = true,
	discoveryDefinitionId = true,
}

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

local function validateContext(event: any): boolean
	local context = event.context
	if not hasOnlyKeys(context, CONTEXT_KEYS) then return false end
	if context.sourceDefinitionId ~= nil and not Id.isDefinitionId(context.sourceDefinitionId) then return false end
	if context.sourceRegionDefinitionId ~= nil and not Id.isDefinitionId(context.sourceRegionDefinitionId) then return false end
	if context.relatedVehicleId ~= nil and not Id.isUniqueId(context.relatedVehicleId, "veh") then return false end
	if context.relatedPartId ~= nil and not Id.isUniqueId(context.relatedPartId, "part") then return false end
	if context.slotDefinitionId ~= nil and not Id.isDefinitionId(context.slotDefinitionId) then return false end
	if context.destinationDefinitionId ~= nil and not Id.isDefinitionId(context.destinationDefinitionId) then return false end
	if context.discoveryDefinitionId ~= nil and not Id.isDefinitionId(context.discoveryDefinitionId) then return false end

	local eventIds = ProvenanceTypes.EventDefinitionIds
	if event.eventDefinitionId == eventIds.Created then
		if context.sourceDefinitionId == nil
			or context.discoveryDefinitionId ~= nil
			or context.relatedPartId ~= nil
			or context.slotDefinitionId ~= nil
			or context.destinationDefinitionId ~= nil then return false end
		if event.entityType == ProvenanceTypes.EntityTypes.Vehicle then
			return context.sourceRegionDefinitionId ~= nil and context.relatedVehicleId == nil
		end
		return context.relatedVehicleId == nil or context.relatedVehicleId ~= event.entityId
	elseif event.eventDefinitionId == eventIds.Discovered then
		return context.discoveryDefinitionId ~= nil
			and context.sourceDefinitionId == nil
			and context.sourceRegionDefinitionId == nil
			and context.relatedVehicleId == nil
			and context.relatedPartId == nil
			and context.slotDefinitionId == nil
			and context.destinationDefinitionId == nil
	elseif event.eventDefinitionId == eventIds.OwnershipTransferred then
		return next(context) == nil
	elseif event.eventDefinitionId == eventIds.PartRemoved then
		if context.sourceDefinitionId ~= nil
			or context.sourceRegionDefinitionId ~= nil
			or context.discoveryDefinitionId ~= nil
			or context.slotDefinitionId == nil
			or context.destinationDefinitionId == nil then return false end
		if event.entityType == ProvenanceTypes.EntityTypes.Vehicle then
			return context.relatedVehicleId == nil and context.relatedPartId ~= nil
		end
		return context.relatedVehicleId ~= nil and context.relatedPartId == nil
	end
	return false
end

function ProvenanceEventValidator.validate(event: any)
	if not hasOnlyKeys(event, EVENT_KEYS)
		or event.schemaVersion ~= ProvenanceTypes.CURRENT_SCHEMA_VERSION
		or not Id.isUniqueId(event.eventId, "history")
		or not ProvenanceTypes.isEventDefinitionId(event.eventDefinitionId)
		or not validEntityIdentity(event.entityType, event.entityId)
		or not ValueValidator.isNonNegativeInteger(event.sequence) or event.sequence < 1
		or (event.previousEventId ~= nil and not Id.isUniqueId(event.previousEventId, "history"))
		or not Id.isOperationId(event.operationId)
		or not positiveUserId(event.actorUserId)
		or not positiveUserId(event.ownerUserIdAfter)
		or (event.ownerUserIdBefore ~= nil and not positiveUserId(event.ownerUserIdBefore))
		or not ValueValidator.isNonNegativeInteger(event.occurredAt)
		or not ValueValidator.isNonNegativeInteger(event.recordedAt)
		or event.recordedAt < event.occurredAt
		or not validateContext(event) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.provenance.event")
	end

	local eventIds = ProvenanceTypes.EventDefinitionIds
	if event.eventDefinitionId == eventIds.Created then
		if event.sequence ~= 1 or event.previousEventId ~= nil or event.ownerUserIdBefore ~= nil
			or event.actorUserId ~= event.ownerUserIdAfter then
			return Result.err(ErrorCodes.INVALID_STATE, "error.provenance.created")
		end
	elseif event.eventDefinitionId == eventIds.Discovered then
		if event.sequence <= 1 or event.previousEventId == nil
			or event.ownerUserIdBefore ~= event.ownerUserIdAfter
			or event.actorUserId ~= event.ownerUserIdBefore then
			return Result.err(ErrorCodes.INVALID_STATE, "error.provenance.discovered")
		end
	elseif event.eventDefinitionId == eventIds.OwnershipTransferred then
		if event.sequence <= 1 or event.previousEventId == nil or event.ownerUserIdBefore == nil
			or event.ownerUserIdBefore == event.ownerUserIdAfter
			or event.actorUserId ~= event.ownerUserIdBefore then
			return Result.err(ErrorCodes.INVALID_STATE, "error.provenance.ownership")
		end
	elseif event.eventDefinitionId == eventIds.PartRemoved then
		if event.sequence <= 1 or event.previousEventId == nil or event.ownerUserIdBefore == nil
			or event.ownerUserIdBefore ~= event.ownerUserIdAfter
			or event.actorUserId ~= event.ownerUserIdBefore then
			return Result.err(ErrorCodes.INVALID_STATE, "error.provenance.part_removed")
		end
	end
	return Result.ok(event)
end

function ProvenanceEventValidator.validateChain(events: any, expectedEntityType: string?, expectedEntityId: string?)
	if not ValueValidator.isArray(events) or #events < 1 or #events > ProvenanceConfig.MaxEventsPerEntity then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.provenance.chain_size")
	end
	local entityType = expectedEntityType or events[1].entityType
	local entityId = expectedEntityId or events[1].entityId
	if not validEntityIdentity(entityType, entityId) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.provenance.chain_entity")
	end

	local previousEvent: any = nil
	local seenEventIds = {}
	local seenOperationEvents = {}
	local currentOwnerUserId: number? = nil
	for index, event in events do
		local validation = ProvenanceEventValidator.validate(event)
		if not validation.ok then return validation end
		if event.entityType ~= entityType or event.entityId ~= entityId or event.sequence ~= index
			or seenEventIds[event.eventId] then
			return Result.err(ErrorCodes.CONFLICT, "error.provenance.chain_identity")
		end
		seenEventIds[event.eventId] = true
		local operationEventKey = event.operationId .. ":" .. event.eventDefinitionId
		if seenOperationEvents[operationEventKey] then
			return Result.err(ErrorCodes.CONFLICT, "error.provenance.chain_replay")
		end
		seenOperationEvents[operationEventKey] = true

		if index == 1 then
			if event.eventDefinitionId ~= ProvenanceTypes.EventDefinitionIds.Created then
				return Result.err(ErrorCodes.INVALID_STATE, "error.provenance.chain_genesis")
			end
		else
			if event.eventDefinitionId == ProvenanceTypes.EventDefinitionIds.Created
				or event.previousEventId ~= previousEvent.eventId
				or event.ownerUserIdBefore ~= currentOwnerUserId
				or event.occurredAt < previousEvent.occurredAt
				or event.recordedAt < previousEvent.recordedAt then
				return Result.err(ErrorCodes.INVALID_STATE, "error.provenance.chain_order")
			end
		end
		previousEvent = event
		currentOwnerUserId = event.ownerUserIdAfter
	end
	return Result.ok({
		entityType = entityType,
		entityId = entityId,
		eventCount = #events,
		ownerUserId = currentOwnerUserId,
		headEventId = previousEvent.eventId,
	})
end

return table.freeze(ProvenanceEventValidator)
