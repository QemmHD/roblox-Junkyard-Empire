--!strict

local PartRecordTypes = {
	CURRENT_SCHEMA_VERSION = 1,
	LocationStates = table.freeze({
		Inventory = "Inventory",
		Installed = "Installed",
		Pending = "Pending",
	}),
}

export type PartRecord = {
	schemaVersion: number,
	uid: string,
	definitionId: string,
	contentVersion: number,
	categoryDefinitionId: string,
	condition: number,
	wear: number,
	configurationDefinitionId: string?,
	originalVehicleId: string?,
	compatibleVehicleDefinitionIds: {[string]: boolean},
	value: {
		currencyDefinitionId: string,
		baseAmount: number,
		lastEstimatedAmount: number?,
	},
	location: {
		state: string,
		ownerUserId: number,
		vehicleId: string?,
		slotDefinitionId: string?,
	},
	createdAt: number,
	updatedAt: number,
}

return table.freeze(PartRecordTypes)

