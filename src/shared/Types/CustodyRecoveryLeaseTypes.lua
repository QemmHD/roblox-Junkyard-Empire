--!strict

export type RecoveryLeaseRecord = {
	schemaVersion: number,
	runId: string,
	epoch: number,
	acquiredAt: number,
	cancelRequested: boolean,
	cancelRequestedAt: number?,
}

export type RecoveryCursorRecord = {
	schemaVersion: number,
	epoch: number,
	nextOperationId: string?,
	lastCompletedOperationId: string?,
	updatedAt: number,
}

local CustodyRecoveryLeaseTypes = {
	CURRENT_SCHEMA_VERSION = 1,
}

return table.freeze(CustodyRecoveryLeaseTypes)
