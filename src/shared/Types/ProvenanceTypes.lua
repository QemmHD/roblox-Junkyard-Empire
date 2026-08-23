--!strict

export type EntityType = "Vehicle" | "Part"

export type ProvenanceContext = {
	sourceDefinitionId: string?,
	sourceRegionDefinitionId: string?,
	relatedVehicleId: string?,
	relatedPartId: string?,
	slotDefinitionId: string?,
	destinationDefinitionId: string?,
	discoveryDefinitionId: string?,
}

export type ProvenanceEvent = {
	schemaVersion: number,
	eventId: string,
	eventDefinitionId: string,
	entityType: EntityType,
	entityId: string,
	sequence: number,
	previousEventId: string?,
	operationId: string,
	actorUserId: number,
	ownerUserIdBefore: number?,
	ownerUserIdAfter: number,
	occurredAt: number,
	recordedAt: number,
	context: ProvenanceContext,
}

local ProvenanceTypes = {
	CURRENT_SCHEMA_VERSION = 1,
	EntityTypes = table.freeze({
		Vehicle = "Vehicle",
		Part = "Part",
	}),
	EventDefinitionIds = table.freeze({
		Created = "provenance_created",
		Discovered = "provenance_discovered",
		OwnershipTransferred = "provenance_ownership_transferred",
		PartRemoved = "provenance_part_removed",
	}),
}

function ProvenanceTypes.isEntityType(value: any): boolean
	return value == ProvenanceTypes.EntityTypes.Vehicle or value == ProvenanceTypes.EntityTypes.Part
end

function ProvenanceTypes.entityTypeForId(value: any): string?
	if type(value) ~= "string" then return nil end
	if string.sub(value, 1, 4) == "veh_" then return ProvenanceTypes.EntityTypes.Vehicle end
	if string.sub(value, 1, 5) == "part_" then return ProvenanceTypes.EntityTypes.Part end
	return nil
end

function ProvenanceTypes.isEventDefinitionId(value: any): boolean
	for _, eventDefinitionId in ProvenanceTypes.EventDefinitionIds do
		if value == eventDefinitionId then return true end
	end
	return false
end

return table.freeze(ProvenanceTypes)
