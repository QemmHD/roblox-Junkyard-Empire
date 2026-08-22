--!strict

local BuildConfig = {
	Environment = "Development",
	Phase = 2,
	BuildVersion = "0.4.3-atomic-custody-foundation",
	ContentVersion = 4,
	SchemaVersion = 2,
	FeatureFlagVersion = 7,
	DataStoreNamespace = "JunkyardEmpire_Development_v1",
	DebugEnabled = true,
}

return table.freeze(BuildConfig)
