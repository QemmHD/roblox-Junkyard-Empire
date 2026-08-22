--!strict

export type EntitlementState = {
	definitionId: string,
	grantedAt: number,
	expiresAt: number?,
}

export type PlayerProfile = {
	schemaVersion: number,
	profileId: string,
	userId: number,
	createdAt: number,
	updatedAt: number,
	lastJoinAt: number,
	currencies: {[string]: number},
	progression: {
		reputation: number,
		businessTierDefinitionId: string,
		unlockedDefinitionIds: {[string]: boolean},
	},
	property: {
		propertyDefinitionId: string,
		unlockedNodeDefinitionIds: {[string]: boolean},
		vehicleSlotIds: {string},
	},
	vehicleIds: {string},
	partIds: {string},
	collection: {
		discoveredDefinitionIds: {[string]: boolean},
		milestoneDefinitionIds: {[string]: boolean},
	},
	settings: {
		musicVolume: number,
		effectsVolume: number,
		reducedMotion: boolean,
		steeringSensitivity: number,
	},
	entitlements: {[string]: EntitlementState},
}

local PlayerProfileTypes = {
	CURRENT_SCHEMA_VERSION = 1,
}

return table.freeze(PlayerProfileTypes)

