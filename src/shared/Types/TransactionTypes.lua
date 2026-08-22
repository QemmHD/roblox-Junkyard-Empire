--!strict

export type TransactionRequest = {
	operationId: string,
	transactionDefinitionId: string,
	intentDefinitionId: string,
	actorUserId: number,
	createdAt: number,
	payload: {[string]: any},
}

export type TransactionStatus = "Pending" | "Committed" | "Rejected" | "Failed"

export type TransactionRecord = {
	schemaVersion: number,
	operationId: string,
	transactionDefinitionId: string,
	intentDefinitionId: string,
	actorUserId: number,
	status: TransactionStatus,
	requestFingerprint: string,
	startedAt: number,
	completedAt: number?,
	resultCode: string?,
	relatedVehicleId: string?,
	relatedPartId: string?,
	currencyDefinitionId: string?,
	delta: number?,
	balanceBefore: number?,
	balanceAfter: number?,
}

local TransactionTypes = {
	CURRENT_SCHEMA_VERSION = 1,
	Statuses = table.freeze({
		Pending = "Pending",
		Committed = "Committed",
		Rejected = "Rejected",
		Failed = "Failed",
	}),
}

function TransactionTypes.isStatus(value: any): boolean
	return type(value) == "string" and TransactionTypes.Statuses[value] ~= nil
end

return table.freeze(TransactionTypes)
