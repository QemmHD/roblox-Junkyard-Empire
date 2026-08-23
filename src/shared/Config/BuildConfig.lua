--!strict

local BuildConfig = {
	Environment = "Development",
	Phase = 2,
	BuildVersion = "0.5.2-recovery-discovery-part-removal",
	ContentVersion = 4,
	SchemaVersion = 2,
	FeatureFlagVersion = 10,
	DataStoreNamespace = "JunkyardEmpire_Development_v1",
	DebugEnabled = true,
}

return table.freeze(BuildConfig)
