--!strict

export type DiscoveryWriteSet = {
	schemaVersion: number,
	operationId: string,
	actorUserId: number,
	ownerUserId: number,
	discoveryDefinitionId: string,
	relatedVehicleId: string,
	partRecords: {any},
	events: {any},
	preparedAt: number,
}

local DiscoveryWriteSetTypes = {
	CURRENT_SCHEMA_VERSION = 1,
}

return table.freeze(DiscoveryWriteSetTypes)
