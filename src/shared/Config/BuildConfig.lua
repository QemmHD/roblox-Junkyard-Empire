--!strict

local BuildConfig = {
	Environment = "Development",
	Phase = 2,
	BuildVersion = "0.4.5-custody-state-hydration",
	ContentVersion = 4,
	SchemaVersion = 2,
	FeatureFlagVersion = 9,
	DataStoreNamespace = "JunkyardEmpire_Development_v1",
	DebugEnabled = true,
}

return table.freeze(BuildConfig)
