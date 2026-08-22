--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local ProvenanceTypes = require(Shared.Types.ProvenanceTypes)
local DeepFreeze = require(Shared.Util.DeepFreeze)
local ErrorCodes = require(Shared.Util.ErrorCodes)
local Id = require(Shared.Util.Id)
local Result = require(Shared.Util.Result)
local PartRecordValidator = require(Shared.Validation.PartRecordValidator)
local ProvenanceEventValidator = require(Shared.Validation.ProvenanceEventValidator)
local VehicleRecordValidator = require(Shared.Validation.VehicleRecordValidator)

local ProvenanceEventFactory = {}

local function recordIdentity(record: any)
	local entityType = ProvenanceTypes.entityTypeForId(record and record.uid)
	if entityType == ProvenanceTypes.EntityTypes.Vehicle then
		local validation = VehicleRecordValidator.validate(record)
		if not validation.ok then return validation end
		return Result.ok({ entityType = entityType, ownerUserId = record.ownerUserId })
	elseif entityType == ProvenanceTypes.EntityTypes.Part then
		local validation = PartRecordValidator.validate(record)
		if not validation.ok then return validation end
		return Result.ok({ entityType = entityType, ownerUserId = record.location.ownerUserId })
	end
	return Result.err(ErrorCodes.VALIDATION_FAILED, "error.provenance.record_identity")
end

function ProvenanceEventFactory.createGenesis(record: any, input: any)
	local identity = recordIdentity(record)
	if not identity.ok then return identity end
	if type(input) ~= "table" or not Id.isOperationId(input.operationId)
		or not Id.isDefinitionId(input.sourceDefinitionId)
		or (input.sourceRegionDefinitionId ~= nil and not Id.isDefinitionId(input.sourceRegionDefinitionId))
		or (input.relatedVehicleId ~= nil and not Id.isUniqueId(input.relatedVehicleId, "veh"))
		or type(record.provenance) ~= "table" or #record.provenance.historyEventIds ~= 1 then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.provenance.genesis_input")
	end
	if identity.value.entityType == ProvenanceTypes.EntityTypes.Vehicle and input.sourceRegionDefinitionId == nil then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.provenance.genesis_region")
	end
	local event = {
		schemaVersion = ProvenanceTypes.CURRENT_SCHEMA_VERSION,
		eventId = record.provenance.historyEventIds[1],
		eventDefinitionId = ProvenanceTypes.EventDefinitionIds.Created,
		entityType = identity.value.entityType,
		entityId = record.uid,
		sequence = 1,
		previousEventId = nil,
		operationId = input.operationId,
		actorUserId = identity.value.ownerUserId,
		ownerUserIdBefore = nil,
		ownerUserIdAfter = identity.value.ownerUserId,
		occurredAt = record.createdAt,
		recordedAt = record.createdAt,
		context = {
			sourceDefinitionId = input.sourceDefinitionId,
			sourceRegionDefinitionId = input.sourceRegionDefinitionId,
			relatedVehicleId = input.relatedVehicleId,
		},
	}
	local validation = ProvenanceEventValidator.validate(event)
	if not validation.ok then return validation end
	return Result.ok(DeepFreeze.copy(event))
end

return table.freeze(ProvenanceEventFactory)
