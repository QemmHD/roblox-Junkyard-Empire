--!strict

local FeatureFlags = {
	FoundationDiagnostics = true,
	FoundationArchitecture = true,
	WreckProbabilityInfrastructure = true,
	CraneRecoveryVerticalSlice = true,
	PropertyUpgradePrototype = true,
	CoreDomainPrototype = false,
	RemoteEndpoints = true,
	AnalyticsDispatch = false,
	Acquisition = true,
	Inspection = false,
	Repairs = false,
	Disposition = true,
	Persistence = false,
	EconomyMutations = false,
	Monetization = false,
	MultiplayerEconomy = false,
}

return table.freeze(FeatureFlags)
