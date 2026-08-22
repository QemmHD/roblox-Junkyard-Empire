--!strict

local RecoveryResultTypes = {
	CURRENT_SCHEMA_VERSION = 2,
}

export type RecoveryResult = {
	schemaVersion: number,
	auditId: string,
	transactionId: string,
	playerUserId: number,
	poolId: string,
	poolVersion: number,
	generationSeed: number,
	selectedVehicleDefinitionId: string,
	selectedTrimDefinitionId: string,
	vehicleRecord: any,
	partRecords: {any},
	partRecordIds: {string},
	provenanceEvents: {any},
	overallFloat: number,
	conditionBandId: string,
	mechanicalHealth: number,
	originality: any,
	history: any,
	rarity: any,
	preliminaryValue: any,
	guarantee: any,
	createdAt: number,
}

return table.freeze(RecoveryResultTypes)
