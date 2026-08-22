--!strict

local BuildConfig = {
	Environment = "Development",
	Phase = 1,
	BuildVersion = "0.1.0-core-loop-prototype",
	ContentVersion = 2,
	SchemaVersion = 1,
	FeatureFlagVersion = 2,
	DataStoreNamespace = "JunkyardEmpire_Development_v1",
	DebugEnabled = true,
}

return table.freeze(BuildConfig)
