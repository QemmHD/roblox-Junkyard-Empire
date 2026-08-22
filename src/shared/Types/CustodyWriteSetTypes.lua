--!strict

export type CustodyWriteSet = {
	schemaVersion: number,
	operationId: string,
	actorUserId: number,
	ownerUserIdBefore: number,
	ownerUserIdAfter: number,
	vehicleId: string,
	vehicleRecord: any,
	partRecords: {any},
	events: {any},
	preparedAt: number,
}

local CustodyWriteSetTypes = {
	CURRENT_SCHEMA_VERSION = 1,
}

return table.freeze(CustodyWriteSetTypes)
