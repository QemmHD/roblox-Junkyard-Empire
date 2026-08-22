--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local DeterministicRng = require(Shared.Util.DeterministicRng)

local migrations = {}

migrations[1] = function(record: any)
	record.schemaVersion = 2
	record.originalFloat = math.max(0, math.min(1, record.wear or 0.5))
	record.wearSeed = DeterministicRng.deriveSeed(record.createdAt, "part_wear:" .. record.uid)
	record.wearPatternSeed = DeterministicRng.deriveSeed(record.createdAt, "part_pattern:" .. record.uid)
	record.mechanicalHealth = math.max(0, math.min(1, record.condition or 0))
	record.originalityType = if record.originalVehicleId ~= nil then "FactoryOriginal" else "OEMReplacement"
	record.matchingNumbers = false
	record.originalVehicleSerial = nil
	record.restoration = { state = "Untouched", visualQuality = 0, historyEventIds = {} }
	record.discovery = { discoveredAt = nil, originalDiscovererUserId = nil }
	record.provenance = { tagDefinitionIds = {}, historyEventIds = {} }
	record.marketData = { lastSalePrice = nil, highestSalePrice = nil, previousOwnerCount = 0, auctionCount = 0 }
	record.value = {
		currencyDefinitionId = record.value.currencyDefinitionId,
		lastEstimatedAmount = record.value.lastEstimatedAmount,
		valuedAt = record.updatedAt,
	}
	record.lockedByOperationId = nil
	record.condition = nil
	record.wear = nil
	record.compatibleVehicleDefinitionIds = nil
	return record
end

return table.freeze(migrations)
