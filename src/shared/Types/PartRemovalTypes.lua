--!strict

export type PartRemovalWriteSet = {
	schemaVersion: number,
	operationId: string,
	actorUserId: number,
	vehicleId: string,
	partId: string,
	slotDefinitionId: string,
	destinationDefinitionId: string,
	vehicleRecord: any,
	partRecord: any,
	events: {any},
	preparedAt: number,
}

export type PartRemovalReceipt = {
	schemaVersion: number,
	operationId: string,
	vehicleId: string,
	itemInstanceId: string,
	partDefinitionId: string,
	slotDefinitionId: string,
	destinationDefinitionId: string,
	locationState: string,
	remainingInstalledPartCount: number,
	completedAt: number,
}

local PartRemovalTypes = {
	WRITE_SET_SCHEMA_VERSION = 1,
	RECEIPT_SCHEMA_VERSION = 1,
}

return table.freeze(PartRemovalTypes)
