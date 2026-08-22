--!strict

local FeatureFlags = {
	FoundationDiagnostics = true,
	Acquisition = false,
	Inspection = false,
	Repairs = false,
	Disposition = false,
	Persistence = false,
	EconomyMutations = false,
	Monetization = false,
	MultiplayerEconomy = false,
}

return table.freeze(FeatureFlags)

