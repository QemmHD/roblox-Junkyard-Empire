--!strict

export type CustodySnapshot = {
	schemaVersion: number,
	operationId: string,
	baselineRecovery: any,
	journalEntry: any,
	transactionRecord: any,
	capturedAt: number,
}

local CustodySnapshotTypes = {
	CURRENT_SCHEMA_VERSION = 1,
}

return table.freeze(CustodySnapshotTypes)
