--!strict

local BuildConfig = {
	Environment = "Development",
	Phase = 3,
	BuildVersion = "0.5.0-phase-3-crane-vertical-slice",
	ContentVersion = 4,
	SchemaVersion = 2,
	FeatureFlagVersion = 5,
	DataStoreNamespace = "JunkyardEmpire_Development_v1",
	DebugEnabled = true,
}

return table.freeze(BuildConfig)
