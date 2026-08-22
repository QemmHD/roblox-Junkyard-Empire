--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local DeterministicRng = require(Shared.Util.DeterministicRng)

local function legacySerial(record: any): string
	local compact = string.upper(string.gsub(record.uid or "", "[^0-9a-f]", ""))
	local suffix = string.sub(compact, math.max(1, #compact - 7), #compact)
	return "LEGACY-" .. string.format("%08s", suffix):gsub(" ", "0")
end

local migrations = {}

migrations[1] = function(record: any)
	record.schemaVersion = 2
	record.vehicleHistorySeed = DeterministicRng.deriveSeed(record.generationSeed, "vehicle_history")
	record.vehicleSerial = legacySerial(record)
	record.acquisition.sourceRegionDefinitionId = record.acquisition.sourceRegionDefinitionId or "starter_region"
	record.colors = record.colors or {
		originalColorDefinitionId = "unknown_factory_color",
		currentColorDefinitionId = "unknown_factory_color",
	}
	record.matchingNumbersPotential = record.matchingNumbersPotential == true
	record.removedPartHistory = record.removedPartHistory or {}
	record.restoration.state = record.restoration.state or "Untouched"
	record.restoration.historyEventIds = record.restoration.historyEventIds or {}
	record.provenance.originalDiscovererUserId = record.provenance.originalDiscovererUserId
	record.provenance.discoveredAt = record.provenance.discoveredAt
	record.marketData = record.marketData or {
		lastSalePrice = nil,
		highestSalePrice = nil,
		previousOwnerCount = 0,
		auctionCount = 0,
	}
	record.lockedByOperationId = record.lockedByOperationId
	return record
end

return table.freeze(migrations)
