--!strict

export type DeliveryReceipt = {
	schemaVersion: number,
	operationId: string,
	recoveryId: string,
	vehicleId: string,
	ownerUserId: number,
	state: string,
	completedAt: number,
}

local RecoveryPartLoopTypes = {
	DELIVERY_RECEIPT_SCHEMA_VERSION = 1,
}

return table.freeze(RecoveryPartLoopTypes)
