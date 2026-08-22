--!strict

export type RemovedPartHistoryEntry = {
	partId: string,
	slotDefinitionId: string,
	removedAt: number,
	operationId: string,
}

export type VehicleRecord = {
	schemaVersion: number,
	uid: string,
	definitionId: string,
	contentVersion: number,
	generationSeed: number,
	vehicleHistorySeed: number,
	vehicleSerial: string,
	state: string,
	ownerUserId: number,
	configuration: { trimDefinitionId: string, optionDefinitionIds: {[string]: boolean} },
	acquisition: { sourceDefinitionId: string, sourceRegionDefinitionId: string, acquiredAt: number, operationId: string? },
	condition: {[string]: number},
	mileage: number,
	originality: number,
	colors: { originalColorDefinitionId: string, currentColorDefinitionId: string },
	matchingNumbersPotential: boolean,
	installedPartIds: {[string]: string},
	removedPartHistory: {RemovedPartHistoryEntry},
	discoveries: { revealedTraitDefinitionIds: {[string]: boolean} },
	restoration: { state: string, completedRepairDefinitionIds: {[string]: boolean}, historyEventIds: {string} },
	customization: { appliedDefinitionIds: {[string]: boolean} },
	valuation: { currencyDefinitionId: string, estimatedMinimum: number, estimatedMaximum: number, valuedAt: number },
	provenance: {
		tagDefinitionIds: {[string]: boolean},
		historyEventIds: {string},
		originalDiscovererUserId: number?,
		discoveredAt: number?,
	},
	marketData: { lastSalePrice: number?, highestSalePrice: number?, previousOwnerCount: number, auctionCount: number },
	lockedByOperationId: string?,
	createdAt: number,
	updatedAt: number,
}

local VehicleRecordTypes = { CURRENT_SCHEMA_VERSION = 2 }

return table.freeze(VehicleRecordTypes)
