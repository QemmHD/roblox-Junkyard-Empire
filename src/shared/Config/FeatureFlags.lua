--!strict

local FeatureFlags = {
	FoundationDiagnostics = true,
	CoreDomainPrototype = true,
	RemoteEndpoints = false,
	AnalyticsDispatch = false,
	Acquisition = true,
	Inspection = true,
	Repairs = false,
	Disposition = false,
	Persistence = false,
	EconomyMutations = true,
	Monetization = false,
	MultiplayerEconomy = false,
}

return table.freeze(FeatureFlags)
