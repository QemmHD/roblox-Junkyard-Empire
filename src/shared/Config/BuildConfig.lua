--!strict

local BuildConfig = {
	Environment = "Development",
	Phase = 1,
	BuildVersion = "0.3.0-master-foundation",
	ContentVersion = 3,
	SchemaVersion = 2,
	FeatureFlagVersion = 3,
	DataStoreNamespace = "JunkyardEmpire_Development_v1",
	DebugEnabled = true,
}

return table.freeze(BuildConfig)
