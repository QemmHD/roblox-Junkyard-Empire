--!strict

export type CustodyRecoveryOutcome = {
	schemaVersion: number,
	operationId: string,
	status: "Committed",
	writeSet: any,
	ledgerReplayed: boolean,
	journalReplayed: boolean,
}

local CustodyRecoveryTypes = {
	CURRENT_SCHEMA_VERSION = 1,
}

return table.freeze(CustodyRecoveryTypes)
