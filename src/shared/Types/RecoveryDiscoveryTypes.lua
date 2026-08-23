--!strict

local RecoveryDiscoveryTypes = {
	CURRENT_SCHEMA_VERSION = 1,
}

export type RegistrationReceipt = {
	schemaVersion: number,
	recoveryId: string,
	transactionId: string,
	vehicleInstanceId: string,
	vehicleDefinitionId: string,
	ownerUserId: number,
	sourcePoolId: string,
	generatedAt: number,
	structuralCondition: number,
	installedPartInstanceIds: {[string]: string},
	partInstanceCount: number,
	provenanceEventCount: number,
}

return table.freeze(RecoveryDiscoveryTypes)
