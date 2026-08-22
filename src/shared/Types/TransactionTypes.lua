--!strict

export type TransactionRequest = {
	operationId: string,
	transactionDefinitionId: string,
	intentDefinitionId: string,
	actorUserId: number,
	createdAt: number,
	payload: {[string]: any},
}

local TransactionTypes = {}

return table.freeze(TransactionTypes)

