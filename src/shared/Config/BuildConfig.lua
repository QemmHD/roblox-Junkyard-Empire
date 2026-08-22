--!strict

local BuildConfig = {
	Environment = "Development",
	Phase = 2,
	BuildVersion = "0.4.0-phase-2-wreck-pools",
	ContentVersion = 4,
	SchemaVersion = 2,
	FeatureFlagVersion = 4,
	DataStoreNamespace = "JunkyardEmpire_Development_v1",
	DebugEnabled = true,
}

return table.freeze(BuildConfig)
