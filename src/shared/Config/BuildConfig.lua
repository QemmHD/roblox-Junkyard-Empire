--!strict

local BuildConfig = {
	Environment = "Development",
	BuildVersion = "0.0.3-phase-0-gate",
	ContentVersion = 1,
	SchemaVersion = 1,
	FeatureFlagVersion = 1,
	DataStoreNamespace = "JunkyardEmpire_Development_v1",
	DebugEnabled = true,
}

return table.freeze(BuildConfig)
