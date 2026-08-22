--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local PlayerProfileTypes = require(Shared.Types.PlayerProfileTypes)

local PlayerProfileFactory = {}

function PlayerProfileFactory.create(userId: number, timestamp: number)
	assert(userId > 0 and userId % 1 == 0, "userId must be a positive integer")
	assert(timestamp >= 0 and timestamp % 1 == 0, "timestamp must be a non-negative integer")

	return {
		schemaVersion = PlayerProfileTypes.CURRENT_SCHEMA_VERSION,
		profileId = "profile_" .. tostring(userId),
		userId = userId,
		createdAt = timestamp,
		updatedAt = timestamp,
		lastJoinAt = timestamp,
		currencies = {
			cash = 0,
			scrap_material = 0,
		},
		progression = {
			reputation = 0,
			businessTierDefinitionId = "business_tier_starter",
			unlockedDefinitionIds = {},
		},
		property = {
			propertyDefinitionId = "starter_yard_01",
			unlockedNodeDefinitionIds = {},
			vehicleSlotIds = {},
		},
		vehicleIds = {},
		partIds = {},
		collection = {
			discoveredDefinitionIds = {},
			milestoneDefinitionIds = {},
		},
		settings = {
			musicVolume = 0.7,
			effectsVolume = 0.8,
			reducedMotion = false,
			steeringSensitivity = 1,
		},
		entitlements = {},
	}
end

return table.freeze(PlayerProfileFactory)

