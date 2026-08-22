--!strict

local PartRecordTypes = {
	CURRENT_SCHEMA_VERSION = 2,
	LocationStates = table.freeze({ Inventory = "Inventory", Installed = "Installed", Pending = "Pending" }),
}

export type PartRecord = {
	schemaVersion: number,
	uid: string,
	definitionId: string,
	contentVersion: number,
	categoryDefinitionId: string,
	originalFloat: number,
	wearSeed: number,
	wearPatternSeed: number,
	mechanicalHealth: number,
	configurationDefinitionId: string?,
	originalityType: string,
	matchingNumbers: boolean,
	originalVehicleId: string?,
	originalVehicleSerial: string?,
	restoration: { state: string, visualQuality: number, historyEventIds: {string} },
	discovery: { discoveredAt: number?, originalDiscovererUserId: number? },
	provenance: { tagDefinitionIds: {[string]: boolean}, historyEventIds: {string} },
	marketData: { lastSalePrice: number?, highestSalePrice: number?, previousOwnerCount: number, auctionCount: number },
	value: { currencyDefinitionId: string, lastEstimatedAmount: number?, valuedAt: number },
	location: { state: string, ownerUserId: number, vehicleId: string?, slotDefinitionId: string? },
	lockedByOperationId: string?,
	createdAt: number,
	updatedAt: number,
}

return table.freeze(PartRecordTypes)
