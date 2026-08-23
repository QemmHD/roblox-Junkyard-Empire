--!strict

local FeatureFlags = {
	FoundationDiagnostics = true,
	FoundationArchitecture = true,
	WreckProbabilityInfrastructure = true,
	CollectorDiscoveryInfrastructure = true,
	ProvenanceInfrastructure = true,
	AtomicCustodyInfrastructure = true,
	CustodyJournalInfrastructure = true,
	CustodyStateHydrationInfrastructure = true,
	CustodySnapshotInfrastructure = true,
	CustodyStartupRecoveryInfrastructure = true,
	CustodyRecoveryLeaseInfrastructure = true,
	CoreDomainPrototype = false,
	RemoteEndpoints = false,
	AnalyticsDispatch = false,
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
