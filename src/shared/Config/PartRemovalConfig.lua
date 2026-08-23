--!strict

local PartRemovalConfig = {
	Version = 1,
	DestinationDefinitionId = "player_part_storage",
	MaximumRemovedPartHistory = 64,
	AllowedVehicleStates = table.freeze({
		Stored = true,
		InBay = true,
		Dismantling = true,
	}),
}

return table.freeze(PartRemovalConfig)
