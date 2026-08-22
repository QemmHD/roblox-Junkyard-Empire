--!strict

export type VehiclePartSlotDefinition = {
	slotDefinitionId: string,
	categoryDefinitionId: string,
	defaultPartDefinitionId: string,
	required: boolean,
	matchingNumbersEligible: boolean,
}

export type VehicleDefinition = {
	schemaVersion: number,
	definitionId: string,
	contentVersion: number,
	displayNameKey: string,
	manufacturerDefinitionId: string,
	bodyStyleDefinitionId: string,
	productionYearMinimum: number,
	productionYearMaximum: number,
	baseValue: number,
	conditionZoneDefinitionIds: {string},
	trimDefinitionIds: {string},
	colorDefinitionIds: {string},
	partSlots: {VehiclePartSlotDefinition},
	faultDefinitionIds: {string},
	positiveTraitDefinitionIds: {string},
	tags: {[string]: boolean},
}

local VehicleDefinitionTypes = {
	CURRENT_SCHEMA_VERSION = 1,
}

return table.freeze(VehicleDefinitionTypes)
