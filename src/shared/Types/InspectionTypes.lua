--!strict

export type InspectionProgress = {
	schemaVersion: number,
	playerUserId: number,
	vehicleId: string,
	recoveryAuditId: string,
	revealedFactDefinitionIds: {[string]: boolean},
	completedActionDefinitionIds: {[string]: boolean},
	revision: number,
	startedAt: number,
	updatedAt: number,
}

export type InspectionView = {
	schemaVersion: number,
	vehicleId: string,
	revision: number,
	completedActionDefinitionIds: {string},
	unknownFactDefinitionIds: {string},
	availableActionDefinitionIds: {string},
	lockedActionDefinitionIds: {string},
	known: {[string]: any},
}

local InspectionTypes = {
	CURRENT_SCHEMA_VERSION = 1,
	VIEW_SCHEMA_VERSION = 1,
}

return table.freeze(InspectionTypes)
