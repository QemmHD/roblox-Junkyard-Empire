--!strict

export type PartDefinition = {
	schemaVersion: number,
	definitionId: string,
	contentVersion: number,
	displayNameKey: string,
	categoryDefinitionId: string,
	compatibleVehicleDefinitionIds: {string},
	compatibleSlotDefinitionIds: {string},
	minFloat: number,
	maxFloat: number,
	baseValue: number,
	resaleFloor: number,
	partSignificance: number,
	collectorDemand: number,
	matchingNumbersEligible: boolean,
	allowedOriginalityTypes: {string},
	tags: {[string]: boolean},
}

local PartDefinitionTypes = {
	CURRENT_SCHEMA_VERSION = 1,
}

return table.freeze(PartDefinitionTypes)
