--!strict

local VehicleRecordTypes = {
	CURRENT_SCHEMA_VERSION = 1,
}

export type VehicleRecord = {
	schemaVersion: number,
	uid: string,
	definitionId: string,
	contentVersion: number,
	generationSeed: number,
	state: string,
	ownerUserId: number,
	configuration: {
		trimDefinitionId: string,
		optionDefinitionIds: {[string]: boolean},
	},
	acquisition: {
		sourceDefinitionId: string,
		acquiredAt: number,
		operationId: string?,
	},
	condition: {[string]: number},
	mileage: number,
	originality: number,
	installedPartIds: {[string]: string},
	discoveries: {
		revealedTraitDefinitionIds: {[string]: boolean},
	},
	restoration: {
		completedRepairDefinitionIds: {[string]: boolean},
	},
	customization: {
		appliedDefinitionIds: {[string]: boolean},
	},
	valuation: {
		currencyDefinitionId: string,
		estimatedMinimum: number,
		estimatedMaximum: number,
		valuedAt: number,
	},
	provenance: {
		tagDefinitionIds: {[string]: boolean},
		historyEventIds: {string},
	},
	createdAt: number,
	updatedAt: number,
}

return table.freeze(VehicleRecordTypes)

