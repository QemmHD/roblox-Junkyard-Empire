--!strict

local BuildConfig = {
	Environment = "Development",
	Phase = 2,
	BuildVersion = "0.5.1-recovery-discovery-integration",
	ContentVersion = 4,
	SchemaVersion = 2,
	FeatureFlagVersion = 7,
	DataStoreNamespace = "JunkyardEmpire_Development_v1",
	DebugEnabled = true,
}

return table.freeze(BuildConfig)
