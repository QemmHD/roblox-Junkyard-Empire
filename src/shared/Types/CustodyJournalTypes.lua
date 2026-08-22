--!strict

export type CustodyJournalStatus = "Pending" | "Committed"

export type CustodyJournalEntry = {
	schemaVersion: number,
	operationId: string,
	status: CustodyJournalStatus,
	writeSet: any,
	stagedAt: number,
	committedAt: number?,
}

local CustodyJournalTypes = {
	CURRENT_SCHEMA_VERSION = 1,
	Statuses = table.freeze({
		Pending = "Pending",
		Committed = "Committed",
	}),
}

function CustodyJournalTypes.isStatus(value: any): boolean
	return value == CustodyJournalTypes.Statuses.Pending or value == CustodyJournalTypes.Statuses.Committed
end

return table.freeze(CustodyJournalTypes)
