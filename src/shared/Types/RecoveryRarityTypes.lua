--!strict

export type RarityTier =
	"Common"
	| "Uncommon"
	| "Rare"
	| "Epic"
	| "Legendary"
	| "Mythic"
	| "Historic"

local ORDER = table.freeze({
	Common = 1,
	Uncommon = 2,
	Rare = 3,
	Epic = 4,
	Legendary = 5,
	Mythic = 6,
	Historic = 7,
})

local RecoveryRarityTypes = {
	ORDER = ORDER,
	TIERS = table.freeze({ "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Historic" }),
}

function RecoveryRarityTypes.isTier(value: any): boolean
	return type(value) == "string" and ORDER[value] ~= nil
end

function RecoveryRarityTypes.rank(value: string): number
	return ORDER[value] or 0
end

function RecoveryRarityTypes.maximum(first: string, second: string): string
	return if RecoveryRarityTypes.rank(first) >= RecoveryRarityTypes.rank(second) then first else second
end

return table.freeze(RecoveryRarityTypes)
